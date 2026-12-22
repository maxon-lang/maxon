---
feature: closure-result-inference
status: stable
keywords: [closure, inference, literals, E3005]
category: type-system
---

# Inferred closure results

## Documentation

A closure with no declared or expected result widens a bare number to the unnamed type of its
family. Two closures that give different constants can therefore occupy the same variable.
A use of the stored closure cannot supply an alias for the result after the fact.

## Tests

<!-- test: a-local-unsigned-constant-can-supply-an-inferred-result -->
```maxon
function main() returns ExitCode
	let n = 9223372036854775808
	let b = true
	let f = function() gives [n]
	let g = function() gives n if b else 0
	let xs = f()
	print("{try xs.get(0) otherwise 0} {g()}\n")
	return 0
end 'main'
```
```stdout
9223372036854775808 9223372036854775808
```

<!-- test: a-captured-constant-and-a-literal-share-the-result-type -->
```maxon
function main() returns ExitCode
	let b = true
	let a = (1, 2)
	var pair = function() gives a if b else (1, 2)
	let (first, _) = pair()
	pair = function() gives (300, 400)
	let (_, last) = pair()
	let saved = [1: 2]
	var read = function() gives saved if b else [1: 2]
	let before = read()
	read = function() gives [300: 400]
	let after = read()
	print("{first} {last} {try before.get(1) otherwise 0} {try after.get(300) otherwise 0}\n")
	return 0
end 'main'
```
```stdout
1 400 2 400
```

<!-- test: unsigned-results-and-rebuilt-literals-keep-their-values -->
```maxon
let Half = 9223372036854775808

function main() returns ExitCode
	let high = function() gives Half
	let other = function() gives 18446744073709551615
	let both = [high, other]
	let last = try both.get(1) otherwise panic("missing closure")
	print("{high()} {last()}\n")
	let numbers = [1, 2]
	var read = function() gives numbers
	let before = read()
	read = function() gives [300, 400]
	let after = read()
	print("{try before.get(1) otherwise 0} {try after.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```stdout
9223372036854775808 18446744073709551615
2 400
```

<!-- test: a-conditional-and-a-match-give-wide-columns -->
```maxon
function main() returns ExitCode
	let c = true
	var choose = function() gives [1, 2] if c else [3, 4]
	let before = choose()
	choose = function() gives [300, 400]
	let after = choose()
	var pair = function() gives match c 'pick'
		true gives (1, 2)
		default gives (3, 4)
	end 'pick'
	let (first, _) = pair()
	pair = function() gives (300, 400)
	let (_, last) = pair()
	print("{try before.get(0) otherwise 0} {try after.get(0) otherwise 0} {first} {last}\n")
	return 0
end 'main'
```
```stdout
1 300 1 400
```

<!-- test: a-float-closure-can-be-replaced-and-selected -->
```maxon
let K = 0.5

function main() returns ExitCode
	var f = function() gives K
	print("{f() == 0.5}\n")
	f = function() gives 2.0
	let g = function() gives 3.5
	let both = [f, g]
	let chosen = f if f() > g() else g
	let first = try both.get(0) otherwise panic("missing closure")
	print("{first() == 2.0} {chosen() == 3.5}\n")
	f = g
	print("{f() == 3.5}\n")
	return 0
end 'main'
```
```stdout
true
true true
true
```

<!-- test: integer-ranges-and-bare-numbers-in-collections-widen -->
```maxon
function main() returns ExitCode
	let c = true
	var pick = function() gives (1 if c else 2)
	pick = function() gives (3 if c else 4)
	var pair = function() gives (1, 2)
	pair = function() gives (5, 6)
	let (left, right) = pair()
	var sequence = function() gives [1, 2]
	sequence = function() gives [7, 8]
	let items = sequence()
	let item = try items.get(1) otherwise panic("missing element")
	var lookup = function() gives [1: 0.5]
	lookup = function() gives [2: 1.5]
	let values = lookup()
	let value = try values.get(2) otherwise panic("missing value")
	print("{pick()} {left} {right} {item} {value == 1.5}\n")
	return 0
end 'main'
```
```stdout
3 5 6 8 true
```

<!-- test: a-closure-keeps-a-named-or-expected-result -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias ReadRatio = function() returns Ratio

function runR(f ReadRatio) returns Ratio
	return f()
end 'runR'

function main() returns ExitCode
	let named = function() gives 0.5 as Ratio
	let declared = function() returns Ratio gives 0.5
	let word = function() gives "yes"
	let flag = function() gives true
	print("{runR(named) == runR(declared)} {runR(function() gives 0.5) == 0.5} {word()} {flag()}\n")
	return 0
end 'main'
```
```stdout
true true yes true
```

<!-- test: error.a-closure-result-cannot-take-a-float-alias-at-a-call -->
```maxon
typealias Ratio = float(0.0 to 1.0)

function takeR(value Ratio)
	print("{value}\n")
end 'takeR'

function main() returns ExitCode
	let f = function() gives 0.5
	takeR(f())
	let y = f()
	takeR(y)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:2: argument type mismatch for 'value': expected 'Ratio', got 'FullRangeFloat' — 'Ratio' does not hold every value of 'FullRangeFloat': cast it with 'as Ratio', which fails or converts a value outside 'Ratio', or give it a type that 'Ratio' holds
error E3005: <fragment>:12:2: argument type mismatch for 'value': expected 'Ratio', got 'FullRangeFloat' — 'Ratio' does not hold every value of 'FullRangeFloat': cast it with 'as Ratio', which fails or converts a value outside 'Ratio', or give it a type that 'Ratio' holds
```

<!-- test: error.a-stored-closure-cannot-take-an-expected-result -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias ReadRatio = function() returns Ratio

function runR(f ReadRatio)
	print("{f()}\n")
end 'runR'

function main() returns ExitCode
	var f = function() gives 0.5
	runR(f)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:2: argument type mismatch for 'f': expected 'fn() returns Ratio', got 'fn() returns FullRangeFloat'
```

<!-- test: error.an-inferred-range-cannot-take-a-narrow-alias -->
```maxon
typealias Small = int(0 to 3)

function takeS(value Small)
	print("{value}\n")
end 'takeS'

function main() returns ExitCode
	let c = true
	let f = function() gives (1 if c else 2)
	takeS(f())
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:2: Value -9223372036854775808 is outside the range of 'Small' (int(0 to 3)) — 'Small' does not hold every value of 'int(-9223372036854775808 to 9223372036854775807)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```
