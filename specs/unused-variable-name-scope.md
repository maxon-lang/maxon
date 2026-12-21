---
feature: unused-variable-name-scope
status: stable
keywords: [variables, unused, scope, for, closure]
category: diagnostics
---

# Loop Variables That Share a Name

## Documentation

A loop variable that nothing reads is accepted, whether or not the function mentions another binding of the same
name. Two sequential `for` loops over one variable name are two bindings, each with the scope of its own loop.

A closure body has a scope of its own: a closure parameter that shares its name with a loop variable of the
enclosing function is a binding of its own, and a name the closure reads from the enclosing function (a
capture) is the enclosing binding.

## Tests

<!-- test: a-later-loop-of-the-same-name-excuses-an-earlier-one -->
```maxon
function main() returns ExitCode
	var total = 0 as FullRangeInt
	for i in 0 upto 3 'a'
		total = total + 1
	end 'a'
	for i in 0 upto 3 'b'
		total = total + i
	end 'b'
	return total
end 'main'
```
```exitcode
6
```

<!-- test: a-closure-capture-of-that-name-excuses-a-loop-binding -->
The only mention of `i` in `main` is the one INSIDE the closure, which reaches the
enclosing binding as a CAPTURE. `4 + 1 + 3 = 9`.
```maxon
function main() returns ExitCode
	let i = 5 as FullRangeInt
	let f = function() gives try i + 1 otherwise panic("out of range")
	var total = f()
	for i in 0 upto 3 'a'
		total = try total + 1 otherwise panic("out of range")
	end 'a'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: a-closure-parameter-named-like-a-loop-variable-is-a-binding-of-its-own -->
`i` in the closure is the closure's own parameter, not the loop variable `i` that the body reads beside it: `f(2)`
gives 20 on each of the three laps and the loop's `i` adds 0, 1 and 2, so the total is 63 (it would be 33 if the
closure's `i` were the loop's).
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto 3 'a'
		let f = function(i Integer) gives try i * 10 otherwise panic("out of range")
		total = try total + f(2) + i otherwise panic("out of range")
	end 'a'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
63
```
