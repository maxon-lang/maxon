---
feature: try-block-shadowed-binding
status: experimental
keywords: [try, otherwise, block, error, shadowing, closure]
category: error-handling
---

# A Block-Form `try`'s Error Binding, Shadowed

## Documentation

A block-form `try 'l' … end 'l' otherwise (e) 'h' … end 'h'` binds `(e)` to the one error type its body throws, and
`match e` in the handler dispatches on which case arrived. Maxon permits shadowing, so the handler's body may re-bind
that very name — and when it does, `match e` is a match on the **shadow**, with the shadow's own type and cases. The
error is reached through the binding the handler installed, never through its spelling.

⛔⛔ **THE DEFECT THIS FILE GUARDS IS SILENT.** `try-block.md` says nothing about shadowing, so nothing there can see
it. A lookup of the handler's error keyed on the binding's **source NAME** alone would let any inner `let e = …`
hijack the handler's dispatch: the shadow's `match` would be compiled against the *error's* ordinal instead of against
the shadow's own enum, and `a-shadow-of-the-handlers-error-is-not-the-error` below would exit **11 where 22 is
correct**, with no diagnostic anywhere. Case names are chosen to collide on purpose — with non-colliding names the same
defect surfaces as a loud `E3034`.

**A lossy key used as an identity** — a name distinguishes one handler from another, but not a handler from its own
body.

⚠ **E3084 IS KEYED ON THE IDENTITY TOO.** The dispatch asks *"which value is being discriminated?"*, which a shadow
answers differently and must, and E3084 asks the same question: *"does this handler match the error itself?"*. A
`match` on a shadow of the error's name is a match on another value, so it does not discharge the handler's
obligation, and a handler whose only `match e` names a shadow is refused
(`a-handler-matching-only-a-shadow-does-not-match-the-error`).

## Tests

<!-- test: try-block-shadowed-binding.a-shadow-of-the-handlers-error-is-not-the-error -->
### The shadow's `match` answers **22**; keyed on the name alone it would answer **11**.

`callA(true)` throws, so `ErrA.bad` is the error in flight, and the handler matches it once, as the handler must. It
then shadows `e` with an `Inner` value whose cases are spelled `bad` and `splat` — the same two names `ErrA` carries.
The second `match e` is a match on the shadow, so it must take the `splat` arm (the shadow holds `Inner.splat`) and
answer 22. Keyed on the name alone it would take the error's dispatch and answer 11, which is the `bad` arm — the
error's case, matched against the shadow's arms.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	bad
	splat
end 'ErrA'

enum Inner
	bad
	splat
end 'Inner'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		match e 'error'
			bad then sum = 1
			splat then sum = 2
		end 'error'
		if true 'shadowscope'
			let e = Inner.splat
			match e 'inner'
				bad then sum = 11
				splat then sum = 22
			end 'inner'
		end 'shadowscope'
	end 'h'
	return sum
end 'main'
```
```exitcode
22
```

<!-- test: try-block-shadowed-binding.a-handler-matching-only-a-shadow-does-not-match-the-error -->
E3084's half of the same program: the handler's ONLY `match e` names a shadow, so the error itself is never
discriminated — and that is refused, because the shadow is another value than the error the handler must match.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	bad
	splat
end 'ErrA'

enum Inner
	bad
	splat
end 'Inner'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		if true 'shadowscope'
			let e = Inner.bad
			match e 'inner'
				bad then sum = 44
				splat then sum = 33
			end 'inner'
		end 'shadowscope'
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3084: <fragment>:23:2: otherwise block must contain a match on the error binding 'e'
```

<!-- test: try-block-shadowed-binding.an-unshadowed-binding-is-still-the-error -->
The control the two cases above need: the SAME handler with no shadow at all still reaches the error, so the identity
test rejects a shadow without rejecting the binding itself. `callA(true)` throws `ErrA.splat`, so the `splat` arm must
win.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	bad
	splat
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.splat
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad then sum = 11
			splat then sum = 22
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
22
```

<!-- test: try-block-shadowed-binding.a-handler-cannot-rebind-its-error-in-its-own-scope -->
The shadow needs an inner block: the handler's error is declared in the handler's own scope, so a handler that
matches its error and then re-binds the name at its own top level declares `e` twice in one scope and is refused.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	one
	two
end 'ErrA'

enum Other
	alpha
	beta
end 'Other'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.one
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		match e 'error'
			one then sum = 3
			two then sum = 4
		end 'error'
		let e = Other.beta
		match e 'shadowed'
			alpha then sum = 7
			beta then sum = 9
		end 'shadowed'
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3006: <fragment>:30:3: 'e' is declared twice in this scope
```

<!-- test: error.closure-inside-a-handler-does-not-discharge-e3084 -->
A CLOSURE DECLARED INSIDE A HANDLER is a different function, so neither the handler's error binding nor its E3084
obligation may be visible inside it — a `match e` there names the CLOSURE's own `e`, and the enclosing function's error
is a value the closure does not have. The parser state carrying both is therefore saved and reset per closure, exactly
as the try-block stack beside it is.

The closure's `e` is its parameter, a different value from the handler's error, so its `match e` does not discharge
the handler's obligation: the handler never matches its error, and the program is refused.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	bad
	splat
end 'ErrA'

enum Inner
	bad
	splat
end 'Inner'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		let pick = function(e Inner) returns Score gives match e 'inner'
			bad gives 3
			splat gives 8
		end 'inner'
		sum = pick(Inner.splat)
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3084: <fragment>:23:2: otherwise block must contain a match on the error binding 'e'
```

<!-- test: try-block-shadowed-binding.closure-inside-a-handler-matches-its-own-binding -->
The same shape with the handler's own obligation discharged: the closure's `e` is its PARAMETER, so its
`match e` dispatches on `Inner` and answers 8, while the handler's `match e` reaches the error and takes the
`ErrA.bad` arm — which is the error really in flight.

```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	bad
	splat
end 'ErrA'

enum Inner
	bad
	splat
end 'Inner'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		sum = callA(true)
	end 'work' otherwise (e) 'h'
		let pick = function(e Inner) returns Score gives match e 'inner'
			bad gives 3
			splat gives 8
		end 'inner'
		match e 'k'
			bad then sum = pick(Inner.splat)
			splat then sum = pick(Inner.bad)
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
8
```
