---
feature: returned-places
status: experimental
keywords: [returns, borrowed, conditional, match, let, var, for, cursor, view, ownership]
category: ownership
---

# The places a `returns borrowed` function may return

## Documentation

A `returns borrowed T` function returns a place that the caller lent, however the `return` spells it.

- **A conditional or a `match`** returned is each of its branches returned: each is judged as its own `return`, and a
  branch that gives no value stands for nothing.
- **A `let` or a `for` variable** bound to a borrowed result is what lends it. A `var` is what it was bound to and every
  value stored in it.
- **What is lent from a value that holds a borrow and owns nothing**, as a cursor or a view, lies in what that borrows.
- **A view** is returned by its words, whatever made it or holds it, so what it borrows is what the caller must lend.
  A view that the function takes `consumes`, or that what it takes holds, is such a view: the argument ends with the
  call, and what it borrows is the caller's.
- **A scalar** is returned as its value, which lies in nothing, but by a method that lends it at its address in `self`.
- **A value put in a box**, to be the interface that is returned, is the place that the value is, and a scalar is its value.
- **A place lent to be changed** is a place in `self`, whatever its type. A `mutates self` method that returns a place in
  another parameter, or a value that lies in no place, on any `return` lends only to be read on every one.

Each case here is a program that is refused. The programs that are accepted are in the corpus.

## Tests

<!-- test: error.branch-a-place-in-a-local -->
### A branch names a place in a local
The local ends with the function, whichever branch is taken.

```maxon
typealias Names = Array with String

function pick(all Names, first bool) returns borrowed String
	let mine = ["local"] as Names
	return (try mine.get(0) otherwise panic("range")) if first else (try all.get(0) otherwise panic("range"))
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-place-in-a-local.maxon:6:14: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.branch-a-value-made-here -->
### A branch gives a value made here
A branch that borrows does not lend for one that makes its value.

```maxon
typealias Names = Array with String

function byIf(a String, b String, first bool) returns borrowed String
	return a if first else b.clone()
end 'byIf'

function byMatch(a String, b String, first bool) returns borrowed String
	return match first 'which'
		true gives a
		false gives "{b} and more"
	end 'which'
end 'byMatch'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-value-made-here.maxon:5:27: 'byIf' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-a-value-made-here.maxon:11:15: 'byMatch' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.branch-a-place-of-a-temporary -->
### A branch names a place of a temporary
What the temporary lends ends with the statement.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function made() returns Names
	return ["made"]
end 'made'

function pick(all Names, first bool) returns borrowed String
	return at0(made()) if first else at0(all)
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-place-of-a-temporary.maxon:13:13: 'pick' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.branch-inside-a-lent-trys-fallback -->
### A conditional that a lent try falls back to
A return distributes over no 'try' that gives a value on a failure, so the branches are not returned by themselves.

```maxon
typealias Names = Array with String

function pick(all Names, first bool) returns borrowed String
	return try all.get(5) otherwise ("one" if first else "two")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-inside-a-lent-trys-fallback.maxon:5:41: 'pick' returns a borrowed place, and this conditional is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the conditional outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
```

<!-- test: error.branch-in-a-try-with-a-fallback -->
### A conditional or a match in a try with a fallback
The fallback would be made once for each branch, so the program writes it in a 'try' of each branch that can fail.

```maxon
typealias Names = Array with String

function at(names Names, i ElementIndex) returns borrowed String
	return try names.get(i) otherwise panic("range")
end 'at'

function byIf(a Names, b Names, first bool) returns borrowed String
	return try (a.get(5) if first else b.get(0)) otherwise at(a, i: 0)
end 'byIf'

function byMatch(a Names, b Names, first bool) returns borrowed String
	return try (match first 'which'
		true gives a.get(5)
		false gives at(b, i: 0)
	end 'which') otherwise at(a, i: 0)
end 'byMatch'

function byFallback(a Names, b Names, first bool) returns borrowed String
	return try a.get(5) otherwise (at(a, i: 0) if first else at(b, i: 0))
end 'byFallback'

function inABranch(a Names, b Names, first bool) returns borrowed String
	return (try (a.get(5) if first else b.get(0)) otherwise at(a, i: 0)) if first else at(b, i: 0)
end 'inABranch'

function inATry(a Names, b Names, first bool) returns borrowed String
	return try (try (a.get(5) if first else b.get(0)) otherwise a.get(0)) otherwise panic("range")
end 'inATry'

type Pair
	export var a as Names
	export var b as Names

	function toBeChanged(mutates self, first bool) returns borrowed String
		return try (a.get(5) if first else b.get(0)) otherwise "none"
	end 'toBeChanged'
end 'Pair'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:9:23: 'byIf' returns a borrowed place, and this conditional is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the conditional outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:13:14: 'byMatch' returns a borrowed place, and this 'match' is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the 'match' outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:20:45: 'byFallback' returns a borrowed place, and this conditional is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the conditional outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:24:24: 'inABranch' returns a borrowed place, and this conditional is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the conditional outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:28:28: 'inATry' returns a borrowed place, and this conditional is in a 'try' that gives a value on a failure, so its branches are not each returned by themselves; write the conditional outside the 'try', and give each branch that can fail a 'try' of its own, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-in-a-try-with-a-fallback.maxon:36:24: 'toBeChanged' lends a place to be changed, and a try that gives a value on a failure lends the place, or its fallback, only to be read; leave on a failure, as a try block does, or declare 'returns T' to give a value
```

<!-- test: error.branch-converted-to-the-result -->
### A branch that does not go to the declared result
Each branch is converted as its own 'return' is, and is refused as that is, at the branch.

```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 1000)

service Teller has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function tag()
	end 'tag'
end 'Teller'

service Other has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function tag()
	end 'tag'
end 'Other'

function anotherService(a Teller.owner, b Other.owner, first bool) returns borrowed Teller.handle
	return a if first else b
end 'anotherService'

function matchAnotherService(a Teller.owner, b Other.owner, first bool) returns borrowed Teller.handle
	return match first 'which'
		true gives a
		false gives b
	end 'which'
end 'matchAnotherService'

function anotherType(a Teller.owner, b String, first bool) returns borrowed Teller.handle
	return a if first else b
end 'anotherType'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/returned-places/error.branch-converted-to-the-result.maxon:25:25: Cannot return 'Other.owner' from function declared to return 'Teller.handle'
error E3005: specs/returned-places/error.branch-converted-to-the-result.maxon:31:15: Cannot return 'Other.owner' from function declared to return 'Teller.handle'
error E3005: specs/returned-places/error.branch-converted-to-the-result.maxon:36:25: Cannot return 'String' from function declared to return 'Teller.handle'
```

<!-- test: error.branch-an-owner-made-there -->
### A branch that spawns the owner of the handle returned

```maxon
service Teller has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function tag()
	end 'tag'
end 'Teller'

function pick(a Teller.owner, first bool) returns borrowed Teller.handle
	return a if first else spawn Teller.create()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/returned-places/error.branch-an-owner-made-there.maxon:12:25: a spawn gives the owner of a service, 'Teller.owner', and only a 'Teller.handle' is kept here, so the owner would be dropped, but an owner ends its service and is never dropped: bind it with 'let' first and pass its '.handle'
```

<!-- test: error.branch-a-number-that-may-not-fit -->
### A branch is a number that may not fit the result
A branch is held to the range of the result by what is known where it is taken, and no other branch is.

```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 1000)

typealias Wides = Array with Wide

function byIf(a Wide, b Small, first bool) returns borrowed Small
	return a if first else b
end 'byIf'

function byMatch(a Wide, b Small, first bool) returns borrowed Small
	return match first 'which'
		true gives a
		false gives b
	end 'which'
end 'byMatch'

function byTheOtherSide(a Wide, b Small) returns borrowed Small
	return b if a < 5 else a
end 'byTheOtherSide'

function nested(a Wide, b Small, first bool) returns borrowed Small
	return (a if a < 11 else b) if first else (b if a < 11 else a)
end 'nested'

function inATry(all Wides, b Small, first bool) returns borrowed Small
	return try (all.get(0) if first else b) otherwise panic("range")
end 'inATry'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/returned-places/error.branch-a-number-that-may-not-fit.maxon:9:9: the value may not fit Small (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/returned-places/error.branch-a-number-that-may-not-fit.maxon:14:14: the value may not fit Small (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/returned-places/error.branch-a-number-that-may-not-fit.maxon:20:25: the value may not fit Small (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/returned-places/error.branch-a-number-that-may-not-fit.maxon:24:62: the value may not fit Small (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/returned-places/error.branch-a-number-that-may-not-fit.maxon:28:21: the value may not fit Small (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.branch-a-number-of-another-range-lent-to-be-changed -->
### A branch is a number of another range, lent to be changed
A change through the lend would write a value into the field that its range does not hold.

```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 1000)

type Meter
	export var wide as Wide
	export var small as Small

	function pick(mutates self, first bool) returns borrowed Wide
		return wide if first else small
	end 'pick'

	function matchPick(mutates self, first bool) returns borrowed Wide
		return match first 'which'
			true gives small
			false gives wide
		end 'which'
	end 'matchPick'
end 'Meter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-number-of-another-range-lent-to-be-changed.maxon:11:29: 'pick' lends a place to be changed, and this one is a 'Small', not the 'Wide' declared, which a change through the lend would write into it; declare the result with the place's type, 'returns borrowed Small'
error E3926: specs/returned-places/error.branch-a-number-of-another-range-lent-to-be-changed.maxon:16:15: 'matchPick' lends a place to be changed, and this one is a 'Small', not the 'Wide' declared, which a change through the lend would write into it; declare the result with the place's type, 'returns borrowed Small'
```

<!-- test: error.branch-a-conditional-that-is-an-argument -->
### A conditional that is a call's argument
Only the value returned is distributed over its branches.

```maxon
typealias Names = Array with String

function same(s String) returns borrowed String
	return s
end 'same'

function pick(a String, b String, first bool) returns borrowed String
	return same(a if first else b)
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/returned-places/error.branch-a-conditional-that-is-an-argument.maxon:9:14: 'a' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.clone()' to give it its own copy
error E3900: specs/returned-places/error.branch-a-conditional-that-is-an-argument.maxon:9:30: 'b' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'b.clone()' to give it its own copy
```

<!-- test: error.branch-a-literal-lent-to-be-changed -->
### A literal branch of a place lent to be changed
A literal is only read, so the method lends the field only to be read too.

```maxon
type Shelf
	export var a as String

	static function make() returns Self
		return Self{a: "a"}
	end 'make'

	function pick(mutates self, first bool) returns borrowed String
		return self.a if first else "literal"
	end 'pick'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.make()
	print("{shelf.pick(true)}\n")
	_ = exchange(shelf.pick(true), value: "new")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.branch-a-literal-lent-to-be-changed.maxon:17:21: 'pick' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = pick(...).clone()'
```

<!-- test: error.branch-a-change-of-either-parameter -->
### Changing either parameter that a branch returns from
The caller holds both while it uses the result.

```maxon
typealias Names = Array with String

function byIf(a Names, b Names, first bool) returns borrowed String
	return (try a.get(0) otherwise panic("range")) if first else (try b.get(0) otherwise panic("range"))
end 'byIf'

function byMatch(a Names, b Names, first bool) returns borrowed String
	return match first 'which'
		true gives try a.get(0) otherwise panic("range")
		false gives try b.get(0) otherwise panic("range")
	end 'which'
end 'byMatch'

function ifTheFirst() returns ExitCode
	var a = ["a"] as Names
	let b = ["b"] as Names
	let got = byIf(a, b: b, first: true)
	a.push("more")
	print("{got}\n")
	return 0
end 'ifTheFirst'

function ifTheSecond() returns ExitCode
	let a = ["a"] as Names
	var b = ["b"] as Names
	let got = byIf(a, b: b, first: true)
	b.push("more")
	print("{got}\n")
	return 0
end 'ifTheSecond'

function matchTheFirst() returns ExitCode
	var a = ["a"] as Names
	let b = ["b"] as Names
	let got = byMatch(a, b: b, first: true)
	a.push("more")
	print("{got}\n")
	return 0
end 'matchTheFirst'

function matchTheSecond() returns ExitCode
	let a = ["a"] as Names
	var b = ["b"] as Names
	let got = byMatch(a, b: b, first: true)
	b.push("more")
	print("{got}\n")
	return 0
end 'matchTheSecond'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.branch-a-change-of-either-parameter.maxon:19:2: 'a' is lent to 'got', which is still used at line 20, so 'a' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
error E3186: specs/returned-places/error.branch-a-change-of-either-parameter.maxon:28:2: 'b' is lent to 'got', which is still used at line 29, so 'b' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
error E3186: specs/returned-places/error.branch-a-change-of-either-parameter.maxon:37:2: 'a' is lent to 'got', which is still used at line 38, so 'a' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
error E3186: specs/returned-places/error.branch-a-change-of-either-parameter.maxon:46:2: 'b' is lent to 'got', which is still used at line 47, so 'b' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.branch-a-lender-moved-while-the-result-lives -->
### Moving what lends a result that a branch gives
A result of either branch still borrows from both.

```maxon
typealias Names = Array with String

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(a Names, b Names, first bool) returns borrowed String
	return (try a.get(0) otherwise panic("range")) if first else (try b.get(0) otherwise panic("range"))
end 'pick'

function moves(consumes b Names) returns Count
	let a = ["a"] as Names
	let got = pick(a, b: b, first: true)
	let taken = take(b)
	print("{got}\n")
	return taken
end 'moves'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.branch-a-lender-moved-while-the-result-lives.maxon:15:19: 'b' is lent to 'got', which is still used at line 16, so 'b' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.branch-a-consumed-parameter -->
### A branch names a place of a consumed parameter
The function owns it, so it ends when the function returns.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(consumes all Names, other Names, first bool) returns borrowed String
	return at0(all) if first else at0(other)
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-consumed-parameter.maxon:9:13: 'all' lies in 'all', a 'consumes' parameter, which 'pick' owns and ends when it returns; take 'all' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.branch-through-a-capture -->
### A branch gives what a closure made
A closure lends nothing.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names, first bool) returns borrowed String
	let f = function() gives at0(all).clone()
	return f() if first else at0(all)
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-through-a-capture.maxon:10:9: 'pick' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.branch-across-an-await -->
### A result that a branch gives, held across an await
The task may not change what the result borrows.

```maxon
typealias Names = Array with String

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(a Names, b Names, first bool) returns borrowed String
	return (try a.get(0) otherwise panic("range")) if first else (try b.get(0) otherwise panic("range"))
end 'pick'

function held() returns ExitCode
	var a = ["a"] as Names
	let b = ["b"] as Names
	let got = pick(a, b: b, first: true)
	let p = async waits(a)
	_ = await p
	print("{got}\n")
	return 0
end 'held'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.branch-across-an-await.maxon:17:22: 'a' is lent to 'got', which is still used at line 19, so 'a' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.branch-a-change-while-the-subject-is-held -->
### A call in a branch changes the owner of the subject
The subject is held while its arm runs, also where the arm's value is returned.

```maxon
typealias Names = Array with String

union Held
	some(value String)
	nothing
end 'Held'

type Shelf
	var held as Held
	var names as Names

	static function make() returns Self
		return Self{held: Held.some("held"), names: ["a"]}
	end 'make'

	function after(mutates self, text String) returns borrowed String
		held = Held.nothing
		names.push(text.clone())
		return try names.get(0) otherwise panic("range")
	end 'after'

	function pick(mutates self) returns borrowed String
		return match held 'held'
			some(v) gives self.after(v)
			nothing gives try names.get(0) otherwise panic("range")
		end 'held'
	end 'pick'
end 'Shelf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.branch-a-change-while-the-subject-is-held.maxon:25:18: 'self' is borrowed by a binding of an enclosing match on 'self.held'; match on a copy: 'self.held.clone()', or change it after the match
```

<!-- test: error.branch-what-the-condition-moved -->
### A branch names what the condition moved
The condition runs before either branch.

```maxon
typealias Names = Array with String

function takes(consumes names Names) returns bool
	return names.count() == 0
end 'takes'

function pick(consumes names Names, other String) returns borrowed String
	return (try names.get(0) otherwise panic("range")) if takes(names) else other
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/returned-places/error.branch-what-the-condition-moved.maxon:9:14: use of moved value 'names': its ownership moved to parameter 'names'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.branch-a-binding-of-a-consuming-match -->
### A branch gives what a consuming match binds
The arm owns what it binds, which ends with it.

```maxon
union Held
	some(value String)
	nothing
end 'Held'

function pick(consumes held Held, other String) returns borrowed String
	return match consumes held 'held'
		some(v) gives v
		nothing gives other
	end 'held'
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-a-binding-of-a-consuming-match.maxon:9:17: 'v' lies in the local 'v', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.branch-what-no-place-holds -->
### A branch gives a fallback or an item of a tuple made here
Each branch is judged as its own return: a try's fallback, and every item of a tuple.

```maxon
typealias Names = Array with String

typealias Pair = (String, Names)

function byATry(all Names, other String, first bool) returns borrowed String
	return (try all.get(5) otherwise "{other} made") if first else other
end 'byATry'

function byATuple(a String, all Names, first bool) returns borrowed Pair
	return (a, all) if first else (a.clone(), all)
end 'byATuple'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.branch-what-no-place-holds.maxon:7:35: 'byATry' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.branch-what-no-place-holds.maxon:11:35: 'byATuple' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.branch-a-change-of-what-an-item-of-a-tuple-lies-in -->
### Changing what an item of a tuple lies in
A result whose branches are tuples lies in what every item of every branch does.

```maxon
typealias Names = Array with String

typealias Pair = (String, Names)

function pick(a Names, b Names, c Names, d Names, first bool) returns borrowed Pair
	return (try a.get(0) otherwise panic("range"), b) if first else (try c.get(0) otherwise panic("range"), d)
end 'pick'

function changesA() returns ExitCode
	var a = ["a"] as Names
	let b = ["b"] as Names
	let c = ["c"] as Names
	let d = ["d"] as Names
	let got = pick(a, b: b, c: c, d: d, first: true)
	a.push("more")
	print("{got.0}\n")
	return 0
end 'changesA'

function changesB() returns ExitCode
	let a = ["a"] as Names
	var b = ["b"] as Names
	let c = ["c"] as Names
	let d = ["d"] as Names
	let got = pick(a, b: b, c: c, d: d, first: true)
	b.push("more")
	print("{got.0}\n")
	return 0
end 'changesB'

function changesC() returns ExitCode
	let a = ["a"] as Names
	let b = ["b"] as Names
	var c = ["c"] as Names
	let d = ["d"] as Names
	let got = pick(a, b: b, c: c, d: d, first: true)
	c.push("more")
	print("{got.0}\n")
	return 0
end 'changesC'

function changesD() returns ExitCode
	let a = ["a"] as Names
	let b = ["b"] as Names
	let c = ["c"] as Names
	var d = ["d"] as Names
	let got = pick(a, b: b, c: c, d: d, first: true)
	d.push("more")
	print("{got.0}\n")
	return 0
end 'changesD'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.branch-a-change-of-what-an-item-of-a-tuple-lies-in.maxon:16:2: 'a' is lent to 'got', which is still used at line 17, so 'a' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.branch-a-change-of-what-an-item-of-a-tuple-lies-in.maxon:27:2: 'b' is lent to 'got', which is still used at line 28, so 'b' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.branch-a-change-of-what-an-item-of-a-tuple-lies-in.maxon:38:2: 'c' is lent to 'got', which is still used at line 39, so 'c' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.branch-a-change-of-what-an-item-of-a-tuple-lies-in.maxon:49:2: 'd' is lent to 'got', which is still used at line 50, so 'd' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.branch-a-value-that-is-never-dropped -->
### A value that only its destructor ends
What the condition, the subject or an operand of a branch makes is dropped at the return, and so is a local.

```maxon
type Job
	var n as Count

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	function ready() returns bool
		return n > 0
	end 'ready'

	function end(destructs self)
		print("end\n")
	end 'end'
end 'Job'

function same(a String, job Job) returns borrowed String
	return a if job.ready() else "none"
end 'same'

function byIf(a String, b String) returns borrowed String
	return a if Job.make().ready() else same(b, job: Job.make())
end 'byIf'

function byLocal(a String, b String, first bool) returns borrowed String
	let job = Job.make()
	return match first 'which'
		true gives a
		false gives b
	end 'which'
end 'byLocal'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/returned-places/error.branch-a-value-that-is-never-dropped.maxon:23:18: this value is dropped when the statement ends, because nothing takes it, but 'Job' cannot be dropped ('Job' has a destructor); a 'Job' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/returned-places/error.branch-a-value-that-is-never-dropped.maxon:23:55: this value is dropped when the statement ends, because nothing takes it, but 'Job' cannot be dropped ('Job' has a destructor); a 'Job' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/returned-places/error.branch-a-value-that-is-never-dropped.maxon:28:2: 'job' still holds its value at this 'return', which drops it, but 'Job' cannot be dropped ('Job' has a destructor); a 'Job' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.branch-of-a-closure-s-own-result -->
### A closure's result is a conditional
A closure gives a value of its own, whatever the function around it returns.

```maxon
function pick(a String, b String, first bool) returns borrowed String
	let f = function(c bool) gives a if c else b
	return a if f(first) == a else b
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/returned-places/error.branch-of-a-closure-s-own-result.maxon:3:33: 'a' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.clone()' to give it its own copy
error E3900: specs/returned-places/error.branch-of-a-closure-s-own-result.maxon:3:45: 'b' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'b.clone()' to give it its own copy
```

<!-- test: error.let-a-place-in-a-local -->
### A let of a place in a local
The let is followed to the local, which ends with the function.

```maxon
typealias Names = Array with String

function pick() returns borrowed String
	let mine = ["local"] as Names
	let x = try mine.get(0) otherwise panic("range")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.let-a-place-in-a-local.maxon:7:9: 'x' lies in what it is given: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.let-a-place-of-a-temporary -->
### A let of what a temporary lends
The temporary ends with the statement that binds the let.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function made() returns Names
	return ["made"]
end 'made'

function pick() returns borrowed String
	let x = at0(made())
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.let-a-place-of-a-temporary.maxon:13:14: 'x' is bound to what 'at0' lends from this value, which ends with the statement, so 'x' would outlive it; copy what 'x' is bound to with '.clone()', or bind the value to a variable first
```

<!-- test: error.let-a-read-after-a-change -->
### A let returned after what lends it changed
The read is stale.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(mutates all Names) returns borrowed String
	let x = at0(all)
	all.push("more")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.let-a-read-after-a-change.maxon:10:2: 'all' is lent to 'x', which is still used at line 11, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.let-a-read-after-a-move -->
### A let returned after what lends it was moved
The read is stale.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(consumes all Names) returns borrowed String
	let x = at0(all)
	_ = take(all)
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.let-a-read-after-a-move.maxon:14:11: 'all' is lent to 'x', which is still used at line 15, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.let-through-a-capture -->
### A let of what a closure made
A closure lends nothing.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	let f = function() gives at0(all).clone()
	let x = f()
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.let-through-a-capture.maxon:11:9: 'x' lies in the local 'x', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.let-across-an-await -->
### A let held across an await
The task may not change what the let borrows.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(mutates all Names) returns borrowed String
	let x = at0(all)
	let p = async waits(all)
	_ = await p
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.let-across-an-await.maxon:15:22: 'all' is lent to 'x', which is still used at line 17, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.let-a-change-at-the-caller -->
### Changing what lends a returned let
The caller holds it while it uses the result.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	let x = at0(all)
	return x
end 'pick'

function changes() returns ExitCode
	var all = ["a"] as Names
	let got = pick(all)
	all.push("more")
	print("{got}\n")
	return 0
end 'changes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.let-a-change-at-the-caller.maxon:16:2: 'all' is lent to 'got', which is still used at line 17, so 'all' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.let-lent-to-be-changed -->
### A let or a var returned by a method that changes its receiver
A place lent to be changed is an address, and a local's is in the frame.

```maxon
typealias Names = Array with String

type Shelf
	export var names as Names

	function byLet(mutates self) returns borrowed String
		let x = try names.get(0) otherwise panic("range")
		return x
	end 'byLet'

	function byVar(mutates self) returns borrowed String
		var x = try names.get(0) otherwise panic("range")
		return x
	end 'byVar'
end 'Shelf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.let-lent-to-be-changed.maxon:9:10: 'byLet' lends a place to be changed, which lies in 'self', and 'x' lies in 'x'; return the call that 'x' is bound to in place of 'x', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.let-lent-to-be-changed.maxon:14:10: 'byVar' lends a place to be changed, which lies in 'self', and 'x' lies in 'x'; return the call that lends 'x' its place in place of 'x', or declare 'returns T' to give a value
```

<!-- test: error.box-a-local -->
### A value of a local returned as an interface value
The box that holds it is made at the return and leaves with the result, but names the value in the local.

```maxon
typealias Turns = int(0 to 100)

interface Shown
	function shown() returns String
end 'Shown'

type Tag implements Shown
	export var text as String

	static function make(consumes text String) returns Self
		return Self{text: text}
	end 'make'

	function shown() returns String
		return text.clone()
	end 'shown'
end 'Tag'

type Spot implements Shown
	export var x as Turns
	export var y as Turns

	static function make(x Turns, y Turns) returns Self
		return Self{x: x, y: y}
	end 'make'

	function shown() returns String
		return "{x} {y}"
	end 'shown'
end 'Spot'

extension String implements Shown
	function shown() returns String
		return self.clone()
	end 'shown'
end 'String'

function itself(v Shown) returns borrowed Shown
	return v
end 'itself'

function ofARecord() returns borrowed Shown
	let own = Tag.make("own")
	return own
end 'ofARecord'

function ofARecordInPlace() returns borrowed Shown
	let own = Spot.make(1, y: 2)
	return own
end 'ofARecordInPlace'

function ofACopy(s Spot) returns borrowed Shown
	let copy = s.clone()
	return itself(copy)
end 'ofACopy'

function ofAString(s String) returns borrowed Shown
	let own = "{s} and more"
	return itself(own)
end 'ofAString'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.box-a-local.maxon:45:9: 'own' lies in the local 'own', which ends when 'ofARecord' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-local.maxon:50:9: 'own' lies in the local 'own', which ends when 'ofARecordInPlace' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-local.maxon:55:16: 'copy' lies in the local 'copy', which ends when 'ofACopy' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-local.maxon:60:16: 'own' lies in the local 'own', which ends when 'ofAString' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.box-a-value-made-here -->
### A value made here returned as an interface value
Nothing owns the value that the box names, a default that the call leaves out among them. A scalar needs no owner.

```maxon
typealias Turns = int(0 to 100)

interface Shown
	function shown() returns String
end 'Shown'

type Tag implements Shown
	export var text as String

	static function make(consumes text String) returns Self
		return Self{text: text}
	end 'make'

	function shown() returns String
		return text.clone()
	end 'shown'
end 'Tag'

type Spot implements Shown
	export var x as Turns
	export var y as Turns

	static function make(x Turns, y Turns) returns Self
		return Self{x: x, y: y}
	end 'make'

	function shown() returns String
		return "{x} {y}"
	end 'shown'
end 'Spot'

extension String implements Shown
	function shown() returns String
		return self.clone()
	end 'shown'
end 'String'

function itself(v Shown) returns borrowed Shown
	return v
end 'itself'

function byDefault(v Shown = Spot.make(3, y: 4)) returns borrowed Shown
	return v
end 'byDefault'

function made() returns borrowed Shown
	return Spot.make(1, y: 2)
end 'made'

function passed() returns borrowed Shown
	return itself(Tag.make("own"))
end 'passed'

function text(s String) returns borrowed Shown
	return "{s} and more"
end 'text'

function leftOut() returns borrowed Shown
	return byDefault()
end 'leftOut'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.box-a-value-made-here.maxon:48:14: 'made' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-value-made-here.maxon:52:20: 'passed' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-value-made-here.maxon:56:9: 'text' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.box-a-value-made-here.maxon:60:9: 'leftOut' returns a borrowed place, and 'byDefault' may return a place in its parameter 'v', which this call leaves out: its default is made here, and nothing owns it once 'leftOut' returns; pass 'v' a place 'leftOut' was lent, or declare 'returns T' to give a value
```

<!-- test: error.box-a-consumed-parameter -->
### A parameter that the function takes returned as an interface value
The function owns the value that the box names, and ends it.

```maxon
typealias Turns = int(0 to 100)

interface Shown
	function shown() returns String
end 'Shown'

type Tag implements Shown
	export var text as String

	static function make(consumes text String) returns Self
		return Self{text: text}
	end 'make'

	function shown() returns String
		return text.clone()
	end 'shown'
end 'Tag'

type Spot implements Shown
	export var x as Turns
	export var y as Turns

	static function make(x Turns, y Turns) returns Self
		return Self{x: x, y: y}
	end 'make'

	function shown() returns String
		return "{x} {y}"
	end 'shown'
end 'Spot'

extension String implements Shown
	function shown() returns String
		return self.clone()
	end 'shown'
end 'String'

function taken(consumes s Spot) returns borrowed Shown
	return s
end 'taken'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.box-a-consumed-parameter.maxon:40:9: 's' lies in 's', a 'consumes' parameter, which 'taken' owns and ends when it returns; take 's' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.box-lent-to-be-changed -->
### A value put in a box, lent to be changed
A change of the interface value would reach the box alone.

```maxon
typealias Turns = int(0 to 100)

interface Shown
	function shown() returns String
end 'Shown'

type Tag implements Shown
	export var text as String

	static function make(consumes text String) returns Self
		return Self{text: text}
	end 'make'

	function shown() returns String
		return text.clone()
	end 'shown'
end 'Tag'

type Spot implements Shown
	export var x as Turns
	export var y as Turns

	static function make(x Turns, y Turns) returns Self
		return Self{x: x, y: y}
	end 'make'

	function shown() returns String
		return "{x} {y}"
	end 'shown'
end 'Spot'

extension String implements Shown
	function shown() returns String
		return self.clone()
	end 'shown'
end 'String'

type Board
	export var spot as Spot

	function shown(mutates self) returns borrowed Shown
		return spot
	end 'shown'
end 'Board'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.box-lent-to-be-changed.maxon:43:10: 'shown' returns a borrowed place, and this one would be put in a new box to be the interface it returns; return a place that holds the interface value, or declare 'returns T' to give a value
```

<!-- test: error.let-a-scalar-lent-to-be-changed -->
### A scalar and a view held in a local, lent by a method that changes its receiver
A change would reach the local's word alone, whatever the type of the place. A scalar is lent as its value, to be read, so its
change is refused, and a view of the receiver's is refused where it is returned.

```maxon
typealias Turns = int(0 to 100)

typealias Names = Array with String

typealias Part = ArrayView with String

type Board
	export var turns as Turns
	export var part as Part

	function number(mutates self) returns borrowed Turns
		let n = turns
		return n
	end 'number'

	function made(mutates self) returns borrowed Turns
		return 4
	end 'made'

	function viewed(mutates self) returns borrowed Part
		let v = part
		return v
	end 'viewed'
end 'Board'

function changed(mutates board Board)
	_ = exchange(board.number(), value: 5)
	_ = exchange(board.made(), value: 5)
end 'changed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.let-a-scalar-lent-to-be-changed.maxon:23:10: 'viewed' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
error E2013: specs/returned-places/error.let-a-scalar-lent-to-be-changed.maxon:28:21: 'number' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = number(...).clone()'
error E2013: specs/returned-places/error.let-a-scalar-lent-to-be-changed.maxon:29:21: 'made' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = made(...).clone()'
```

<!-- test: error.for-over-a-local -->
### A for variable over a local
The element lies in the local.

```maxon
typealias Names = Array with String

function pick() returns borrowed String
	let mine = ["local"] as Names
	for x in mine 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-over-a-local.maxon:7:10: 'x' is an element of what its 'for' walks: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.for-over-a-temporary -->
### A for variable over what a temporary lends
What the call lends lies in a value made here, which ends with the loop.

```maxon
typealias Names = Array with String

function made() returns Names
	return ["made"]
end 'made'

function side(a Names) returns borrowed Names
	return a
end 'side'

function pick() returns borrowed String
	for x in side(made()) 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-over-a-temporary.maxon:14:10: 'x' is an element of what its 'for' walks: 'pick' returns a borrowed place, and what that loop walks is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.for-a-change-in-the-loop -->
### Changing what a for walks before returning its variable
The loop holds what it walks.

```maxon
typealias Names = Array with String

function pick(mutates all Names) returns borrowed String
	for x in all 'each'
		all.push("more")
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.for-a-change-in-the-loop.maxon:6:3: 'all' is borrowed by the enclosing loop over 'all', which lends its elements while the body runs; loop over a copy: 'for x in all.clone()', or change it after the loop
```

<!-- test: error.for-a-move-in-the-loop -->
### Moving what a for walks before returning its variable
The loop holds what it walks, and a consumed parameter ends with the function.

```maxon
typealias Names = Array with String

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(consumes all Names) returns borrowed String
	for x in all 'each'
		_ = take(all)
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.for-a-move-in-the-loop.maxon:10:12: 'all' is borrowed by the enclosing loop over 'all', which lends its elements while the body runs; loop over a copy: 'for x in all.clone()', or change it after the loop
error E3926: specs/returned-places/error.for-a-move-in-the-loop.maxon:11:10: 'x' is an element of what its 'for' walks: 'all' lies in 'all', a 'consumes' parameter, which 'pick' owns and ends when it returns; take 'all' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.for-through-a-capture -->
### A for over what a closure made
A closure lends nothing.

```maxon
typealias Names = Array with String

function pick(all Names) returns borrowed String
	let f = function() gives all.clone()
	let mine = f()
	for x in mine 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-through-a-capture.maxon:8:10: 'x' is an element of what its 'for' walks: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.for-across-an-await -->
### A for variable held across an await
The task may not change what the loop walks.

```maxon
typealias Names = Array with String

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(mutates all Names) returns borrowed String
	for x in all 'each'
		let p = async waits(all)
		_ = await p
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.for-across-an-await.maxon:11:23: 'all' is borrowed by the enclosing loop over 'all', which lends its elements while the body runs; loop over a copy: 'for x in all.clone()', or change it after the loop
```

<!-- test: error.for-a-change-at-the-caller -->
### Changing what a returned for variable walks
The caller holds it while it uses the result.

```maxon
typealias Names = Array with String

function pick(all Names) returns borrowed String
	for x in all 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

function changes() returns ExitCode
	var all = ["a"] as Names
	let got = pick(all)
	all.push("more")
	print("{got}\n")
	return 0
end 'changes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.for-a-change-at-the-caller.maxon:14:2: 'all' is lent to 'got', which is still used at line 15, so 'all' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.for-mutates-variable-returned -->
### The variable of a 'for mutates' returned
The variable is the loop's own slot, whose address would be lent.

```maxon
typealias Names = Array with String

type Shelf
	export var names as Names

	function writable(mutates self) returns borrowed String
		for mutates x in names 'each'
			return x
		end 'each'
		panic("empty")
	end 'writable'
end 'Shelf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-mutates-variable-returned.maxon:9:11: 'writable' lends a place to be changed, which lies in 'self', and 'x' lies in 'x'; return the element where it lies, by its index, or through 'match mutates', or declare 'returns T' to give a value
```

<!-- test: error.for-lent-to-be-changed -->
### A for variable returned by a method that changes its receiver
A place lent to be changed is an address, and a local's is in the frame.

```maxon
typealias Names = Array with String

type Shelf
	export var names as Names

	function first(mutates self) returns borrowed String
		for x in names 'each'
			return x
		end 'each'
		panic("empty")
	end 'first'
end 'Shelf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-lent-to-be-changed.maxon:9:11: 'first' lends a place to be changed, which lies in 'self', and 'x' lies in 'x'; return the element where it lies, by its index, or through 'match mutates', or declare 'returns T' to give a value
```

<!-- test: error.for-a-drain -->
### A for variable over a drain
A drain gives its elements away.

```maxon
typealias Names = Array with String

function pick(mutates all Names) returns borrowed String
	for x in all.drain() 'each'
		return x
	end 'each'
	panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.for-a-drain.maxon:6:10: 'x' lies in the local 'x', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.var-a-place-in-a-local -->
### A var of a place in a local
The var is followed to the local, which ends with the function.

```maxon
typealias Names = Array with String

function pick() returns borrowed String
	let mine = ["local"] as Names
	var x = try mine.get(0) otherwise panic("range")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.var-a-place-in-a-local.maxon:7:9: 'x' lies in what it is given: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.var-a-place-of-a-temporary -->
### A var of what a temporary lends
The temporary ends with the statement that binds the var.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function made() returns Names
	return ["made"]
end 'made'

function pick() returns borrowed String
	var x = at0(made())
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.var-a-place-of-a-temporary.maxon:13:14: 'x' is bound to what 'at0' lends from this value, which ends with the statement, so 'x' would outlive it; copy what 'x' is bound to with '.clone()', or bind the value to a variable first
```

<!-- test: error.var-a-read-after-a-change -->
### A var returned after what lends it changed
The read is stale.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(mutates all Names) returns borrowed String
	var x = at0(all)
	all.push("more")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.var-a-read-after-a-change.maxon:10:2: 'all' is lent to 'x', which is still used at line 11, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.var-a-read-after-a-move -->
### A var returned after what lends it was moved
The read is stale.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(consumes all Names) returns borrowed String
	var x = at0(all)
	_ = take(all)
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.var-a-read-after-a-move.maxon:14:11: 'all' is lent to 'x', which is still used at line 15, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.var-through-a-capture -->
### A var given what a closure made
The value is kept by a local, so the var stands for it too.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	let f = function() gives at0(all).clone()
	var x = at0(all)
	x = try all.get(7) otherwise f()
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.var-through-a-capture.maxon:12:9: 'x' lies in what it is given: 'pick' returns a borrowed place, and what its 'try' falls back to is a value made here, which nothing owns once it returns; leave on a failure, as 'otherwise panic(..)' does, or fall back to a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.var-across-an-await -->
### A var held across an await
The task may not change what the var borrows.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(mutates all Names) returns borrowed String
	var x = at0(all)
	let p = async waits(all)
	_ = await p
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.var-across-an-await.maxon:15:22: 'all' is lent to 'x', which is still used at line 17, so 'all' cannot be changed or moved here; copy what 'x' is bound to with '.clone()', or change it after the last use of 'x'
```

<!-- test: error.var-a-change-at-the-caller -->
### Changing what lends a returned var
The caller holds it while it uses the result.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	var x = at0(all)
	return x
end 'pick'

function changes() returns ExitCode
	var all = ["a"] as Names
	let got = pick(all)
	all.push("more")
	print("{got}\n")
	return 0
end 'changes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.var-a-change-at-the-caller.maxon:16:2: 'all' is lent to 'got', which is still used at line 17, so 'all' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.var-given-a-value-that-it-keeps -->
### A var given a value that its assignment keeps
The var stands for every value stored in it, not for its initializer alone.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	var x = at0(all)
	x = try all.get(7) otherwise "made {all.count()} in text of its own that is long enough"
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.var-given-a-value-that-it-keeps.maxon:11:9: 'x' lies in what it is given: 'pick' returns a borrowed place, and what its 'try' falls back to is a value made here, which nothing owns once it returns; leave on a failure, as 'otherwise panic(..)' does, or fall back to a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.var-stored-in-what-is-read-twice -->
### A var stored in an expression that is read twice
What a message holds is read again once the message's type is known, and the var's stores are those of the second reading.

```maxon
typealias Names = Array with String

typealias Tally = int(0 to 1024)

enum GateError implements Error
	shut
end 'GateError'

type Sized uses U
	var n as Tally

	static function of(n Tally) returns Self
		return Self{n: n}
	end 'of'
end 'Sized'

service Box uses T where T implements Droppable has stopPolicy Drain
	var n as Tally

	export function own(mutates self, consumes x Sized with T)
		self.n = 1
	end 'own'

	export function both(mutates self, consumes a Attachment with T, consumes b T)
		self.n = 2
	end 'both'
end 'Box'

typealias TextBox = Box with String

function gate() returns Tally throws GateError
	throw GateError.shut
end 'gate'

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function inAPayload(all Names) returns borrowed String
	_ = Box.Message.both(Attachment.detached if (try gate() otherwise 'h'
		var x = at0(all)
		x = try all.get(7) otherwise "made {all.count()} in text of its own that is long enough"
		return x
	end 'h') > 1 else Attachment.detached, b: "b")
	return at0(all)
end 'inAPayload'

function beside(all Names) returns borrowed String
	_ = [Box.Message.own(Sized.of(try gate() otherwise 'h'
		var x = at0(all)
		x = try all.get(7) otherwise "made {all.count()} in text of its own that is long enough"
		return x
	end 'h')), TextBox.Message.own(Sized.of(1))]
	return at0(all)
end 'beside'

function main() returns ExitCode
	let all = ["a"] as Names
	print("{inAPayload(all)}{beside(all)}\n")
	return 0
end 'main'

union Attachment uses T
	attached(value T)
	detached
end 'Attachment'
```
```maxoncstderr
error E3926: specs/returned-places/error.var-stored-in-what-is-read-twice.maxon:44:10: 'x' lies in what it is given: 'inAPayload' returns a borrowed place, and what its 'try' falls back to is a value made here, which nothing owns once it returns; leave on a failure, as 'otherwise panic(..)' does, or fall back to a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.var-stored-in-what-is-read-twice.maxon:53:10: 'x' lies in what it is given: 'beside' returns a borrowed place, and what its 'try' falls back to is a value made here, which nothing owns once it returns; leave on a failure, as 'otherwise panic(..)' does, or fall back to a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.var-given-a-kept-value-in-a-block -->
### A kept value stored from a nested block or a loop
What a block keeps ends with the block, which the var outlives.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function inABlock(all Names, first bool) returns borrowed String
	var x = at0(all)
	if first then x = try all.get(7) otherwise "made {all.count()} in text of its own that is long enough"
	return x
end 'inABlock'

function inALoop(all Names) returns borrowed String
	var x = at0(all)
	for i in 0 upto 2 'each'
		x = try all.get(7) otherwise "made {i} in text of its own that is long enough"
	end 'each'
	return x
end 'inALoop'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.var-given-a-kept-value-in-a-block.maxon:10:20: 'x' holds only what it was bound to lends from, so it cannot be given what 'get' lends from '"made {all.count()} in text of its own that is long enough"', which it could outlive; bind 'x' to a copy with '.clone()', or lend from what 'x' holds or from 'x' itself
error E3927: specs/returned-places/error.var-given-a-kept-value-in-a-block.maxon:17:7: 'x' holds only what it was bound to lends from, so it cannot be given what 'get' lends from '"made {i} in text of its own that is long enough"', which it could outlive; bind 'x' to a copy with '.clone()', or lend from what 'x' holds or from 'x' itself
```

<!-- test: error.var-given-another-parameters-place -->
### A var given what another parameter lends
A var holds only what it was bound to lends from.

```maxon
typealias Names = Array with String

function pick(a Names, b Names, deep bool) returns borrowed String
	var x = try a.get(0) otherwise panic("range")
	if deep then x = try b.get(0) otherwise panic("range")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.var-given-another-parameters-place.maxon:6:19: 'x' holds only what it was bound to lends from, so it cannot be given what 'get' lends from 'b', which it could outlive; bind 'x' to a copy with '.clone()', or lend from what 'x' holds or from 'x' itself
```

<!-- test: error.var-changed-through-a-parameter -->
### A var of a borrowed result passed to be changed
The var owns nothing to change.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function change(mutates s String)
	s = "changed"
end 'change'

function pick(all Names) returns borrowed String
	var x = at0(all)
	change(x)
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.var-changed-through-a-parameter.maxon:14:9: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
```

<!-- test: error.var-changed-by-a-closure -->
### A closure that changes a var of a borrowed result
The var owns nothing to change.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function change(mutates s String)
	s = "changed"
end 'change'

typealias Step = function() mutates captures

function pick(all Names) returns borrowed String
	var x = at0(all)
	if all.count() > 0 'run'
		var f = (function() gives change(x)) as Step
		f()
	end 'run'
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.var-changed-by-a-closure.maxon:17:36: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
```

<!-- test: error.var-stored-by-a-destructuring -->
### A var of a borrowed result stored by a destructuring
The names take values made here, which the var cannot hold.

```maxon
typealias Names = Array with String

function at0(a Names) returns borrowed String
	return try a.get(0) otherwise panic("range")
end 'at0'

function pick(all Names) returns borrowed String
	var x = at0(all)
	var n = 1 as Count
	(x, n) = ("made {all.count()} in text of its own that is long enough", 2)
	print("{n}\n")
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3901: specs/returned-places/error.var-stored-by-a-destructuring.maxon:11:3: 'x' is bound to a borrowed result and owns nothing, so it can be given only another result lent from what it holds, not a value of its own; bind 'x' to a copy with '.clone()' to give it values, or give the value a variable of its own
```

<!-- test: error.var-given-by-an-exchange-or-a-sets-parameter -->
### A var of a borrowed result given a value by an exchange or a 'sets' parameter
Either would leave in the var what lies in no lender of it.

```maxon
typealias Names = Array with String

function setText(sets s String)
	s = "set"
end 'setText'

function byAnExchange(all Names) returns borrowed String
	var x = try all.get(0) otherwise panic("range")
	_ = exchange(x, value: "exchanged")
	return x
end 'byAnExchange'

function byASetsParameter(all Names) returns borrowed String
	var x = try all.get(0) otherwise panic("range")
	setText(x)
	return x
end 'byASetsParameter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.var-given-by-an-exchange-or-a-sets-parameter.maxon:10:15: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
error E3904: specs/returned-places/error.var-given-by-an-exchange-or-a-sets-parameter.maxon:16:10: 'x' already has a value, but the 'sets' parameter 's' initialises its argument; declare a variable without a value: 'var x as T'
```

<!-- test: error.var-given-by-an-exchange-or-a-mutates-parameter -->
### A var of a borrowed result given a value by an exchange or a 'mutates' parameter
Either would leave in the var what lies in no lender of it.

```maxon
typealias Names = Array with String

function setText(mutates s String)
	s = "set"
end 'setText'

function byAnExchange(all Names) returns borrowed String
	var x = try all.get(0) otherwise panic("range")
	_ = exchange(x, value: "exchanged")
	return x
end 'byAnExchange'

function byAMutatesParameter(all Names) returns borrowed String
	var x = try all.get(0) otherwise panic("range")
	setText(x)
	return x
end 'byAMutatesParameter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.var-given-by-an-exchange-or-a-mutates-parameter.maxon:10:15: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
error E2013: specs/returned-places/error.var-given-by-an-exchange-or-a-mutates-parameter.maxon:16:10: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
```

<!-- test: error.var-assigned-by-a-closure -->
### A closure that assigns a var it captures
The closure changes the var, which owns nothing, and holds it while the closure lives.

```maxon
typealias Names = Array with String

typealias Step = function() returns bool mutates captures

function mayFail(all Names) returns bool throws IterationError
	if all.count() > 0 then throw IterationError.exhausted
	return false
end 'mayFail'

function pick(all Names, other Names) returns borrowed String
	var x = try all.get(0) otherwise panic("range")
	var step = (function() gives try mayFail(other) otherwise 'failed'
		x = try other.get(0) otherwise panic("range")
		return true
	end 'failed') as Step
	_ = step()
	return x
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.var-assigned-by-a-closure.maxon:14:3: 'x' is bound to a borrowed result and owns nothing, so it changes only by an assignment of another result lent from what it holds; bind it to a copy with '.clone()' to change it in place, or change the place it is bound to instead
error E3900: specs/returned-places/error.var-assigned-by-a-closure.maxon:14:17: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into variable 'x'; copy it with '.clone()', or take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
error E3186: specs/returned-places/error.var-assigned-by-a-closure.maxon:18:9: 'x' is borrowed to be changed by 'step', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
```

<!-- test: error.var-declared-without-a-value -->
### A var that is declared without a value
Such a var owns what it is given, and borrows nothing that a later store could lend.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

function text(all Names) returns borrowed String
	var x as String
	x = try all.get(0) otherwise panic("range")
	return x
end 'text'

function view(all Names) returns borrowed String
	var part as Part
	part = try all.slice(0, endIndex: 1) otherwise panic("range")
	return try part.get(0) otherwise panic("range")
end 'view'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/returned-places/error.var-declared-without-a-value.maxon:8:14: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into variable 'x'; copy it with '.clone()', or take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
error E3926: specs/returned-places/error.var-declared-without-a-value.maxon:9:9: 'x' lies in the local 'x', which ends when 'text' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3927: specs/returned-places/error.var-declared-without-a-value.maxon:14:2: this stores a value that borrows 'all' in 'part', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'all'
```

<!-- test: error.cursor-a-place-in-a-local -->
### What a cursor of a local lends
The cursor is followed to the local, which ends with the function.

```maxon
typealias Names = Array with String

function pick() returns borrowed String
	let mine = ["local"] as Names
	let w = try mine.cursor() otherwise panic("empty")
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-a-place-in-a-local.maxon:7:11: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-an-iterator-over-a-local -->
### An iterator of what a cursor of a local lends
The iterator borrows the local.

```maxon
typealias Names = Array with String

function pick() returns StringIterator
	let mine = ["local"] as Names
	let w = try mine.cursor() otherwise panic("empty")
	return try w.current().createIterator() otherwise panic("empty")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.cursor-an-iterator-over-a-local.maxon:7:25: this value borrows 'mine', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'mine' lives
```

<!-- test: error.cursor-a-temporary -->
### A cursor over a temporary
The temporary ends with the statement that binds the cursor.

```maxon
typealias Names = Array with String

function made() returns Names
	return ["made"]
end 'made'

function pick() returns borrowed String
	let w = try made().cursor() otherwise panic("empty")
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.cursor-a-temporary.maxon:9:10: 'w' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.cursor-a-read-after-a-change -->
### What a cursor lends, after what it borrows changed
The cursor is stale.

```maxon
typealias Names = Array with String

function pick(mutates all Names) returns borrowed String
	let w = try all.cursor() otherwise panic("empty")
	all.push("more")
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-a-read-after-a-change.maxon:6:2: 'all' is borrowed by 'w', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.cursor-a-read-after-a-move -->
### What a cursor lends, after what it borrows was moved
The cursor is stale, and a consumed parameter ends with the function.

```maxon
typealias Names = Array with String

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(consumes all Names) returns borrowed String
	let w = try all.cursor() otherwise panic("empty")
	_ = take(all)
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-a-read-after-a-move.maxon:10:11: 'all' is borrowed by 'w', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3926: specs/returned-places/error.cursor-a-read-after-a-move.maxon:11:11: 'all' lies in 'all', a 'consumes' parameter, which 'pick' owns and ends when it returns; take 'all' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.cursor-through-a-capture -->
### A closure that gives a cursor another source
A captured cursor holds only what it already borrows.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Step = function() returns bool mutates captures

function move(mutates w Walk, of Names) returns bool
	w = try of.cursor() otherwise panic("empty")
	return true
end 'move'

function pick(all Names) returns borrowed String
	let other = ["other"] as Names
	var w = try all.cursor() otherwise panic("empty")
	var f = (function() gives move(w, of: other)) as Step
	_ = f()
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.cursor-through-a-capture.maxon:16:28: this stores a value that borrows 'other' in 'w', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
```

<!-- test: error.cursor-across-an-await -->
### A cursor held across an await
The task may not change what the cursor borrows.

```maxon
typealias Names = Array with String

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(mutates all Names) returns borrowed String
	let w = try all.cursor() otherwise panic("empty")
	let p = async waits(all)
	_ = await p
	return w.current()
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-across-an-await.maxon:11:22: 'all' is borrowed by 'w', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.cursor-a-change-at-the-caller -->
### Changing what a returned cursor's element lies in
The caller holds it while it uses the result.

```maxon
typealias Names = Array with String

function pick(all Names) returns borrowed String
	let w = try all.cursor() otherwise panic("empty")
	return w.current()
end 'pick'

function changes() returns ExitCode
	var all = ["a"] as Names
	let got = pick(all)
	all.push("more")
	print("{got}\n")
	return 0
end 'changes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-a-change-at-the-caller.maxon:12:2: 'all' is lent to 'got', which is still used at line 13, so 'all' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.cursor-that-owns-storage -->
### A cursor that owns what it walks
What such a cursor gives lies in the cursor.

```maxon
typealias Names = Array with String

type OwnWalk implements Iterator with String
	export var names as Names

	static function make(consumes names Names) returns Self
		return Self{names: names}
	end 'make'

	function current() returns borrowed String
		return try names.get(0) otherwise panic("range")
	end 'current'

	function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'OwnWalk'

type Bag implements Iterable with (String, OwnWalk)
	export var names as Names

	function createIterator() returns OwnWalk throws IterationError
		return OwnWalk.make(names.clone())
	end 'createIterator'
end 'Bag'

function current(bag Bag) returns borrowed String
	let w = try bag.createIterator() otherwise panic("empty")
	return w.current()
end 'current'

function iterator(bag Bag) returns StringIterator
	let w = try bag.createIterator() otherwise panic("empty")
	return try w.current().createIterator() otherwise panic("empty")
end 'iterator'

function walked(bag Bag) returns borrowed String
	for x in bag 'each'
		return x
	end 'each'
	panic("empty")
end 'walked'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-that-owns-storage.maxon:30:9: 'w' lies in the local 'w', which ends when 'current' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3927: specs/returned-places/error.cursor-that-owns-storage.maxon:35:25: this value borrows 'w', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'w' lives
error E3926: specs/returned-places/error.cursor-that-owns-storage.maxon:40:10: 'x' lies in the local 'x', which ends when 'walked' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-a-scalar-of-a-record-that-owns-nothing -->
### A scalar that a record which owns nothing lends to be changed, returned by another method
Its address lies in the record, which ends with the method, so what leaves is its value, only to be read.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 100)

type Box
	export var view as Part
	export var n as Turns

	static function make(view Part) returns Self
		return Self{view: view, n: 1}
	end 'make'

	function count(mutates self) returns borrowed Turns
		return n
	end 'count'
end 'Box'

type Holder
	export var names as Names

	function counter(mutates self) returns borrowed Turns
		var box = Box.make(try names.slice(0, endIndex: 1) otherwise panic("range"))
		return box.count()
	end 'counter'
end 'Holder'

function changed(mutates holder Holder)
	_ = exchange(holder.counter(), value: 5)
end 'changed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/returned-places/error.cursor-a-scalar-of-a-record-that-owns-nothing.maxon:31:22: 'counter' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = counter(...).clone()'
```

<!-- test: error.cursor-a-scalar-given-at-its-address-by-a-record-that-owns-nothing -->
### A scalar that a record that owns nothing gives at its address
A method that takes `self` as a let gives a scalar of `self` at its address, so what it gives lies in the record, which
may not be changed beside it.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 100)

type Box
	export var view as Part
	export var n as Turns

	static function make(view Part) returns Self
		return Self{view: view, n: 1}
	end 'make'

	function count() returns borrowed Turns
		return n
	end 'count'
end 'Box'

function replaces(mutates turn Turns, mutates box Box, names Names)
	box = Box.make(try names.slice(0, endIndex: 1) otherwise panic("range"))
	turn = 7
end 'replaces'

function main() returns ExitCode
	let names = ["alpha", "beta"] as Names
	var box = Box.make(try names.slice(0, endIndex: 1) otherwise panic("range"))
	replaces(box.count(), box: box, names: names)
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-a-scalar-given-at-its-address-by-a-record-that-owns-nothing.maxon:29:29: 'box' and 'box' overlap, and 'box' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: error.cursor-held-by-a-tuple -->
### A tuple that holds the cursor
Beside what the cursor borrows, the tuple holds the cursor itself by its address, at any depth and under any brand, so
it lies in the cursor too.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Rebranded = ArrayIterator with String

typealias Named = (String, Walk)

typealias Nested = (Named, bool)

typealias Other = (String, Rebranded)

function walkOf(names Names) returns Walk
	return try names.cursor() otherwise panic("empty")
end 'walkOf'

function pairOf(w Walk) returns borrowed Named
	return (w.current(), w)
end 'pairOf'

function nestedOf(w Walk) returns borrowed Nested
	return (pairOf(w), true)
end 'nestedOf'

function otherOf(w Walk) returns borrowed Other
	return (w.current(), w as Rebranded)
end 'otherOf'

function ofALet(all Names) returns borrowed Named
	let w = walkOf(all)
	return pairOf(w)
end 'ofALet'

function ofATemporary(all Names) returns borrowed Named
	return pairOf(walkOf(all))
end 'ofATemporary'

function elementOfALet(all Names) returns borrowed Walk
	let w = walkOf(all)
	let p = pairOf(w)
	return p.1
end 'elementOfALet'

function elementOfATemporary(all Names) returns borrowed Walk
	return pairOf(walkOf(all)).1
end 'elementOfATemporary'

function nested(all Names) returns borrowed Nested
	let w = walkOf(all)
	return nestedOf(w)
end 'nested'

function rebranded(all Names) returns borrowed Other
	let w = walkOf(all)
	return otherOf(w)
end 'rebranded'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:32:16: 'w' lies in the local 'w', which ends when 'ofALet' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:36:16: 'ofATemporary' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:42:11: 'p' lies in what it is given: 'w' lies in the local 'w', which ends when 'elementOfALet' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:46:16: 'elementOfATemporary' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:51:18: 'w' lies in the local 'w', which ends when 'nested' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-held-by-a-tuple.maxon:56:17: 'w' lies in the local 'w', which ends when 'rebranded' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-a-record-held-by-a-tuple -->
### A tuple that holds a record of what lends it
The record owns nothing, and the tuple holds it by its address, so the tuple lies in what holds the record.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 100)

type Inner
	export var view as Part
	export var n as Turns

	static function make(names Names) returns Self
		return Self{view: try names.slice(0, endIndex: 1) otherwise panic("range"), n: 1}
	end 'make'
end 'Inner'

type Mark
	export var inner as Inner

	static function make(names Names) returns Self
		return Self{inner: Inner.make(names)}
	end 'make'

	function pair() returns borrowed Marked
		return (try inner.view.get(0) otherwise panic("range"), inner)
	end 'pair'
end 'Mark'

typealias Marked = (String, Inner)

function pairOf(m Mark) returns borrowed Marked
	return ("a", m.inner)
end 'pairOf'

function ofAMethod(all Names) returns borrowed Marked
	let m = Mark.make(all)
	return m.pair()
end 'ofAMethod'

function ofAFunction(all Names) returns borrowed Marked
	let m = Mark.make(all)
	return pairOf(m)
end 'ofAFunction'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-a-record-held-by-a-tuple.maxon:37:9: 'm' lies in the local 'm', which ends when 'ofAMethod' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.cursor-a-record-held-by-a-tuple.maxon:42:16: 'm' lies in the local 'm', which ends when 'ofAFunction' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-a-payload-held-by-a-tuple -->
### A tuple that holds the cursor of a union
The cursor lies in the union, so the tuple does.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Named = (String, Walk)

function walkOf(names Names) returns Walk
	return try names.cursor() otherwise panic("empty")
end 'walkOf'

union Either
	left(w Walk)
	right
end 'Either'

function pairOf(e Either) returns borrowed Named
	match e 'held'
		left(w) then return (w.current(), w)
		right then panic("right")
	end 'held'
end 'pairOf'

function ofALet(all Names) returns borrowed Named
	let e = Either.left(walkOf(all))
	return pairOf(e)
end 'ofALet'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-a-payload-held-by-a-tuple.maxon:26:16: 'e' lies in the local 'e', which ends when 'ofALet' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-held-by-an-awaited-tuple -->
### A tuple that holds the cursor, awaited
What an awaited call lends lies where the call's own result does.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Named = (String, Walk)

function walkOf(names Names) returns Walk
	return try names.cursor() otherwise panic("empty")
end 'walkOf'

function pairOf(w Walk) returns borrowed Named
	return (w.current(), w)
end 'pairOf'

function awaited(all Names) returns borrowed Named
	let w = walkOf(all)
	let p = async pairOf(w)
	let got = await p
	return got
end 'awaited'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.cursor-held-by-an-awaited-tuple.maxon:20:9: 'got' lies in what it is given: 'w' lies in the local 'w', which ends when 'awaited' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.cursor-changed-while-a-tuple-holds-it -->
### Changing a cursor that a returned tuple holds
The caller holds the cursor while it uses the tuple, so the cursor is not assigned, moved or moved on.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Named = (String, Walk)

function walkOf(names Names) returns Walk
	return try names.cursor() otherwise panic("empty")
end 'walkOf'

function pairOf(w Walk) returns borrowed Named
	return (w.current(), w)
end 'pairOf'

function take(consumes w Walk)
	print("{w.current()}\n")
end 'take'

function assigned(all Names)
	var w = walkOf(all)
	let got = pairOf(w)
	w = walkOf(all)
	print("{got.1.current()}\n")
end 'assigned'

function assignedInALoop(all Names) returns borrowed Walk
	var w = walkOf(all)
	var p = pairOf(w)
	for i in 0 upto 3 'each'
		w = walkOf(all)
	end 'each'
	return p.1
end 'assignedInALoop'

function moved(all Names)
	let w = walkOf(all)
	let got = pairOf(w)
	take(w)
	print("{got.1.current()}\n")
end 'moved'

function movedOn(all Names)
	var w = walkOf(all)
	let got = pairOf(w)
	try w.advance() otherwise panic("one")
	print("{got.1.current()}\n")
end 'movedOn'

function takenApart(all Names)
	var w = walkOf(all)
	let (text, cursor) = pairOf(w)
	w = walkOf(all)
	print("{text} {cursor.current()}\n")
end 'takenApart'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.cursor-changed-while-a-tuple-holds-it.maxon:23:2: 'w' is lent to 'got', which is still used at line 24, so 'w' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.cursor-changed-while-a-tuple-holds-it.maxon:31:3: 'w' is lent to 'p', which is still used at line 33, so 'w' cannot be changed or moved here; change it after the last use of 'p', or copy what 'p' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.cursor-changed-while-a-tuple-holds-it.maxon:39:7: 'w' is lent to 'got', which is still used at line 40, so 'w' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.cursor-changed-while-a-tuple-holds-it.maxon:46:6: 'w' is lent to 'got', which is still used at line 47, so 'w' cannot be changed or moved here; change it after the last use of 'got', or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3186: specs/returned-places/error.cursor-changed-while-a-tuple-holds-it.maxon:53:2: 'w' is lent to 'text', which is still used at line 54, so 'w' cannot be changed or moved here; change it after the last use of 'text'
```

<!-- test: error.cursor-dropped-while-a-tuple-holds-it -->
### A tuple that holds a cursor made in the same statement
The cursor ends with the statement, and the tuple would hold it after that.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Named = (String, Walk)

function walkOf(names Names) returns Walk
	return try names.cursor() otherwise panic("empty")
end 'walkOf'

function pairOf(w Walk) returns borrowed Named
	return (w.current(), w)
end 'pairOf'

function dropped(all Names)
	let got = pairOf(walkOf(all))
	print("{got.1.current()}\n")
end 'dropped'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.cursor-dropped-while-a-tuple-holds-it.maxon:17:19: 'got' is bound to what 'pairOf' lends from this value, which ends with the statement, so 'got' would outlive it; bind the value to a variable first, or copy what 'got' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.view-a-place-in-a-local -->
### A view of a local held in a var
The element lies in the local.

```maxon
typealias Names = Array with String

function pick() returns borrowed String
	let mine = ["local"] as Names
	var view = try mine.slice(0, endIndex: 1) otherwise panic("range")
	return try view.get(0) otherwise panic("range")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.view-a-place-in-a-local.maxon:7:9: 'mine' lies in the local 'mine', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.view-a-temporary -->
### A view of a temporary held in a var
The temporary ends with the statement that binds the var.

```maxon
typealias Names = Array with String

function made() returns Names
	return ["made"]
end 'made'

function pick() returns borrowed String
	var view = try made().slice(0, endIndex: 1) otherwise panic("range")
	return try view.get(0) otherwise panic("range")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-a-temporary.maxon:9:13: 'view' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.view-a-view-of-another-source -->
### A view of another source stored in a view
However it is stored, the var holds only what its initializer borrows.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 100)

typealias Step = function() returns bool mutates captures

function retarget(mutates view Part, of Names) returns bool
	view = try of.slice(0, endIndex: 1) otherwise panic("range")
	return true
end 'retarget'

function paired(of Names) returns (Part, Turns)
	return (try of.slice(0, endIndex: 1) otherwise panic("range"), 1)
end 'paired'

function byAssignment(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	view = try other.slice(0, endIndex: 1) otherwise panic("range")
	return try view.get(0) otherwise panic("range")
end 'byAssignment'

function inABlock(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	if other.count() > 0 then view = try other.slice(0, endIndex: 1) otherwise panic("range")
	return try view.get(0) otherwise panic("range")
end 'inABlock'

function inALoop(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	for _ in 0 upto 2 'each'
		view = try other.slice(0, endIndex: 1) otherwise panic("range")
	end 'each'
	return try view.get(0) otherwise panic("range")
end 'inALoop'

function throughAParameter(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	_ = retarget(view, of: other)
	return try view.get(0) otherwise panic("range")
end 'throughAParameter'

function byADestructuring(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	var turns = 0 as Turns
	(view, turns) = paired(other)
	print("{turns}\n")
	return try view.get(0) otherwise panic("range")
end 'byADestructuring'

function byAClosure(cells Names, other Names) returns borrowed String
	var view = try cells.slice(0, endIndex: 1) otherwise panic("range")
	var step = (function() gives retarget(view, of: other)) as Step
	_ = step()
	return try view.get(0) otherwise panic("range")
end 'byAClosure'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:21:2: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:27:28: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:34:3: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:41:6: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:48:3: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-a-view-of-another-source.maxon:55:31: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
```

<!-- test: error.view-given-by-an-exchange-or-a-sets-parameter -->
### A view in a var given another by an exchange or a 'sets' parameter
Neither passes the store that is held to what the var borrows.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

function setPart(sets part Part, of Names)
	part = try of.slice(0, endIndex: 1) otherwise panic("range")
end 'setPart'

function byAnExchange(all Names, other Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	_ = exchange(view, value: try other.slice(0, endIndex: 1) otherwise panic("range"))
	return try view.get(0) otherwise panic("range")
end 'byAnExchange'

function byASetsParameter(all Names, other Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	setPart(view, of: other)
	return try view.get(0) otherwise panic("range")
end 'byASetsParameter'

function ofNoValueYet(all Names, other Names) returns borrowed String
	var view as Part
	setPart(view, of: other)
	return try view.get(all.count() as ElementIndex) otherwise panic("range")
end 'ofNoValueYet'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-given-by-an-exchange-or-a-sets-parameter.maxon:12:6: 'ArrayView with String' holds a borrow, so it cannot stand for the type parameter 'T', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
error E3904: specs/returned-places/error.view-given-by-an-exchange-or-a-sets-parameter.maxon:18:10: 'view' already has a value, but the 'sets' parameter 'part' initialises its argument; declare a variable without a value: 'var x as T'
error E3927: specs/returned-places/error.view-given-by-an-exchange-or-a-sets-parameter.maxon:24:2: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
```

<!-- test: error.view-given-by-an-exchange-or-a-mutates-parameter -->
### A view in a var given another by an exchange or a 'mutates' parameter
Neither passes the store that is held to what the var borrows.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

function setPart(mutates part Part, of Names)
	part = try of.slice(0, endIndex: 1) otherwise panic("range")
end 'setPart'

function byAnExchange(all Names, other Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	_ = exchange(view, value: try other.slice(0, endIndex: 1) otherwise panic("range"))
	return try view.get(0) otherwise panic("range")
end 'byAnExchange'

function byAMutatesParameter(all Names, other Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	setPart(view, of: other)
	return try view.get(all.count() as ElementIndex) otherwise panic("range")
end 'byAMutatesParameter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-given-by-an-exchange-or-a-mutates-parameter.maxon:12:6: 'ArrayView with String' holds a borrow, so it cannot stand for the type parameter 'T', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
error E3927: specs/returned-places/error.view-given-by-an-exchange-or-a-mutates-parameter.maxon:18:2: this stores a value that borrows 'other' in 'view', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
```

<!-- test: error.view-in-a-record-given-another-source -->
### A view of another source stored in a record that a var holds
The var holds only what its initializer borrows, whether a field of it is assigned or a method stores there.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

type Rec
	export var part as Part

	static function make(part Part) returns Self
		return Self{part: part.clone()}
	end 'make'

	function reset(mutates self, to Part)
		self.part = to.clone()
	end 'reset'
end 'Rec'

function byAField(all Names, other Names) returns borrowed String
	var rec = Rec.make(try all.slice(0, endIndex: 1) otherwise panic("range"))
	rec.part = try other.slice(0, endIndex: 1) otherwise panic("range")
	return try rec.part.get(0) otherwise panic("range")
end 'byAField'

function byAMethod(all Names, other Names) returns borrowed String
	var rec = Rec.make(try all.slice(0, endIndex: 1) otherwise panic("range"))
	rec.reset(try other.slice(0, endIndex: 1) otherwise panic("range"))
	return try rec.part.get(0) otherwise panic("range")
end 'byAMethod'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-in-a-record-given-another-source.maxon:20:2: this stores a value that borrows 'other' in 'rec', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
error E3927: specs/returned-places/error.view-in-a-record-given-another-source.maxon:26:6: this stores a value that borrows 'other' in 'rec', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'other'
```

<!-- test: error.view-a-change-in-the-function -->
### A view's element, after what it borrows changed
The view is stale.

```maxon
typealias Names = Array with String

function pick(mutates all Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	all.push("more")
	return try view.get(0) otherwise panic("range")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.view-a-change-in-the-function.maxon:6:2: 'all' is borrowed by 'view', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.view-a-move-in-the-function -->
### A view's element, after what it borrows was moved
The view is stale, and a consumed parameter ends with the function.

```maxon
typealias Names = Array with String

function take(consumes a Names) returns Count
	return a.count()
end 'take'

function pick(consumes all Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	_ = take(all)
	return try view.get(0) otherwise panic("range")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.view-a-move-in-the-function.maxon:10:11: 'all' is borrowed by 'view', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3926: specs/returned-places/error.view-a-move-in-the-function.maxon:11:9: 'all' lies in 'all', a 'consumes' parameter, which 'pick' owns and ends when it returns; take 'all' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.view-across-an-await -->
### A view held across an await
The task may not change what the view borrows.

```maxon
typealias Names = Array with String

function waits(mutates a Names) returns bool
	a.clear()
	return true
end 'waits'

function pick(mutates all Names) returns borrowed String
	var view = try all.slice(0, endIndex: 1) otherwise panic("range")
	let p = async waits(all)
	_ = await p
	return try view.get(0) otherwise panic("range")
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.view-across-an-await.maxon:11:22: 'all' is borrowed by 'view', which holds a borrow of it until its scope ends, so 'all' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.view-a-change-at-the-caller -->
### Changing what a reassigned view borrows
The caller holds what the initializer borrows while it uses the result.

```maxon
typealias Names = Array with String

function pick(all Names) returns borrowed String
	var view = try all.slice(0, endIndex: 2) otherwise panic("range")
	view = try view.slice(1, endIndex: 2) otherwise panic("range")
	return try view.get(0) otherwise panic("range")
end 'pick'

function changes() returns ExitCode
	var all = ["a", "b"] as Names
	let got = pick(all)
	all.push("more")
	print("{got}\n")
	return 0
end 'changes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/returned-places/error.view-a-change-at-the-caller.maxon:13:2: 'all' is lent to 'got', which is still used at line 14, so 'all' cannot be changed or moved here; copy what 'got' is bound to with '.clone()', or change it after the last use of 'got'
```

<!-- test: error.view-made-of-a-local -->
### A view made here of a local
The view's words leave with the result, but what they borrow ends with the function: a local, a value made in the
statement, or a fallback that borrows a local.

```maxon
typealias Turns = int(0 to 100)

typealias Names = Array with String

typealias Part = ArrayView with String

enum Bad implements Error
	bad
end 'Bad'

function whole(names Names) returns Part
	return try names.slice(0, endIndex: names.count() as ElementIndex) otherwise panic("range")
end 'whole'

function same(p Part) returns borrowed Part
	return p
end 'same'

function may(p Part) returns borrowed Part throws Bad
	if p.count() == 9 then throw Bad.bad
	return p
end 'may'

function direct() returns borrowed Part
	let own = ["own"] as Names
	return whole(own)
end 'direct'

function passedOn() returns borrowed Part
	let own = ["own"] as Names
	return same(whole(own))
end 'passedOn'

function held() returns borrowed Part
	let own = ["own"] as Names
	let v = same(whole(own))
	return v
end 'held'

function ofATemporary() returns borrowed Part
	return same(whole(["own"]))
end 'ofATemporary'

function fallback(p Part) returns borrowed Part
	let own = ["own"] as Names
	return try may(p) otherwise whole(own)
end 'fallback'

function item() returns borrowed (Part, Turns)
	let own = ["own"] as Names
	return (whole(own), 1)
end 'item'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.view-made-of-a-local.maxon:27:9: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
error E3926: specs/returned-places/error.view-made-of-a-local.maxon:32:9: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
error E3926: specs/returned-places/error.view-made-of-a-local.maxon:38:9: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
error E3926: specs/returned-places/error.view-made-of-a-local.maxon:42:9: 'ofATemporary' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.view-made-of-a-local.maxon:47:30: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
error E3927: specs/returned-places/error.view-made-of-a-local.maxon:52:10: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
```

<!-- test: error.view-bound-by-an-if-try -->
### A view that an if try binds
An 'if try' binds no value that holds a borrow, so there is none to return.

```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

enum Bad implements Error
	bad
end 'Bad'

function may(p Part) returns borrowed Part throws Bad
	if p.count() == 9 then throw Bad.bad
	return p
end 'may'

function pick(p Part) returns borrowed Part
	if let v = try may(p) 'given'
		return v
	end 'given'
	return p
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-bound-by-an-if-try.maxon:16:17: 'v' would hold a borrow, which 'if try' cannot bind; bind it with 'let v = try ... otherwise ...'
```

<!-- test: error.view-a-lazy-parameter -->
### A view that a lazy parameter gives
What the view borrows is fixed where each call stands, and no caller holds it, alone or as an item of a tuple.

```maxon
typealias Turns = int(0 to 100)

typealias Names = Array with String

typealias Part = ArrayView with String

function pick(lazy p Part) returns borrowed Part
	return p
end 'pick'

function item(lazy p Part) returns borrowed (Part, Turns)
	return (p, 1)
end 'item'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3986: specs/returned-places/error.view-a-lazy-parameter.maxon:9:9: 'p' lies in the lazy parameter 'p', whose value lives only until the statement that reads it ends, so 'pick' cannot lend it; take the parameter without 'lazy', or declare 'returns T' to give a value
error E3986: specs/returned-places/error.view-a-lazy-parameter.maxon:13:10: 'p' lies in the lazy parameter 'p', whose value lives only until the statement that reads it ends, so 'item' cannot lend it; take the parameter without 'lazy', or declare 'returns T' to give a value
```

<!-- test: error.name-of-a-destructuring-of-an-own-tuple -->
### A name of a destructuring of a tuple made here
The name holds a part of the tuple, which ends with the function.

```maxon
typealias Turns = int(0 to 100)

typealias Names = Array with String

typealias Part = ArrayView with String

typealias Pair = (String, Turns)

typealias Pairs = Array with Pair

function made() returns Pair
	return ("own", 1)
end 'made'

function byLet() returns borrowed String
	let (s, n) = made()
	if n == 0 then panic("none")
	return s
end 'byLet'

function byFor(consumes all Pairs) returns borrowed String
	for (s, n) in all 'each'
		if n > 0 then return s
	end 'each'
	panic("none")
end 'byFor'

function view() returns borrowed Part
	let own = ["own"] as Names
	let (v, n) = (try own.slice(0, endIndex: 1) otherwise panic("range"), 1)
	if n == 0 then panic("none")
	return v
end 'view'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/returned-places/error.name-of-a-destructuring-of-an-own-tuple.maxon:19:9: 's' lies in the local 's', which ends when 'byLet' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3926: specs/returned-places/error.name-of-a-destructuring-of-an-own-tuple.maxon:24:24: 's' lies in what it is given: 'all' lies in 'all', a 'consumes' parameter, which 'byFor' owns and ends when it returns; take 'all' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
error E3926: specs/returned-places/error.name-of-a-destructuring-of-an-own-tuple.maxon:33:9: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
```

<!-- test: error.view-of-a-call-given-either-of-two-views -->
### A view read out of what a call makes of either of two views
What the call is lent may be either view, and one of them is of a local array, so the view cannot be returned.

```maxon
typealias Amount = int(0 to 1000)

typealias Values = Array with Amount

typealias View = ArrayView with Amount

typealias Read = (View, Amount)

type Holder
	export var view as View

	static function make(view View) returns Self
		return Self{view: view}
	end 'make'
end 'Holder'

function read(view View, first bool) returns borrowed Read
	let own = [1, 2] as Values
	let other = try own.slice(0, endIndex: 2) otherwise panic("range")
	return (Holder.make(view if first else other).view, 1)
end 'read'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/returned-places/error.view-of-a-call-given-either-of-two-views.maxon:21:48: this value borrows 'own', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'own' lives
```
