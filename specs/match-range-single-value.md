---
feature: match-range-single-value
status: experimental
keywords: [match, range, to, upto, single-value]
category: control-flow
---

# A Match Range May Cover One Value

## Documentation

A match range pattern that covers exactly one value is accepted, and selects that value alone:

- Inclusive `to` with equal bounds — `5 to 5`, `'a' to 'a'`.
- Exclusive `upto` where lower + 1 == upper (integers and characters, whose domains have an immediate successor) — `5 upto 6`, `'a' upto 'b'`.

The upper bound of an `upto` range is not part of it: `5 upto 6` does not select 6.

A range never spans enum or union CASES: `red to blue` is a syntax error, and an arm names its cases with `or`, one per line.

## Tests

<!-- test: a-range-of-one-value-selects-that-value-alone -->
Each form of a one-value range — inclusive and exclusive, over integers and over characters — selects
its value and neither neighbour. The upper bound of an exclusive range is not selected.
```maxon
typealias Integer = int(i64.min to i64.max)

function inclusive(x Integer) returns Integer
	return match x 'eval'
		5 to 5 gives 1
		default gives 0
	end 'eval'
end 'inclusive'

function exclusive(x Integer) returns Integer
	return match x 'eval'
		5 upto 6 gives 1
		default gives 0
	end 'eval'
end 'exclusive'

function charInclusive(c Character) returns Integer
	return match c 'eval'
		'a' to 'a' gives 1
		default gives 0
	end 'eval'
end 'charInclusive'

function charExclusive(c Character) returns Integer
	return match c 'eval'
		'a' upto 'b' gives 1
		default gives 0
	end 'eval'
end 'charExclusive'

function main() returns ExitCode
	print("{inclusive(4)}{inclusive(5)}{inclusive(6)}\n")
	print("{exclusive(4)}{exclusive(5)}{exclusive(6)}\n")
	print("{charInclusive('a')}{charInclusive('b')}{charExclusive('a')}{charExclusive('b')}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
010
010
1010
```

<!-- test: ok.int-multi-value-range -->
```maxon
function main() returns ExitCode
	let x = 6
	let result = match x 'eval'
		5 to 7 gives 0
		default gives 1
	end 'eval'
	return result
end 'main'
```
```exitcode
0
```

<!-- test: ok.int-upto-two-apart -->
```maxon
function main() returns ExitCode
	let x = 5
	let result = match x 'eval'
		5 upto 7 gives 0
		default gives 1
	end 'eval'
	return result
end 'main'
```
```exitcode
0
```
