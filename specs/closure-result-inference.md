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

<!-- test: error.a-fallback-return-gives-the-closures-result -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function names(ok bool) returns StringArray throws Bad
	if not ok then throw Bad.worse
	return StringArray.create(0)
end 'names'

function main() returns ExitCode
	let f = function() gives try names(false) otherwise return "a text that is not a list of names"
	let r = f()
	print("{r.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-fallback-return-gives-the-closures-result.maxon:12:54: Cannot return 'String' from closure whose result is 'Array with String'
```

<!-- test: error.a-fallback-return-out-of-the-results-range -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function() gives try num(false) otherwise return 4000
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-fallback-return-out-of-the-results-range.maxon:14:52: Value 4000 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: error.a-fallback-return-of-another-type -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function() gives try num(false) otherwise return true
	let g = function() gives try num(false) otherwise return "text"
	print("{f()} {g()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-fallback-return-of-another-type.maxon:14:52: Cannot return 'bool' from closure whose result is 'Percent'
error E3005: specs/closure-result-inference/error.a-fallback-return-of-another-type.maxon:15:52: Cannot return 'String' from closure whose result is 'Percent'
```

<!-- test: error.a-handler-return-under-an-if -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let late = true
	let f = function() gives try num(false) otherwise 'h'
		if late 'l'
			return 4000
		end 'l'
		return 9
	end 'h'
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-handler-return-under-an-if.maxon:17:4: Value 4000 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: error.a-handler-return-in-a-loop-and-a-match -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function(n Percent) gives try num(false) otherwise 'h'
		for i in 0 upto 3 'each'
			if i == n then return "text"
		end 'each'
		match n 'n'
			4 then return 4000
			default then return true
		end 'n'
	end 'h'
	print("{f(4)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-handler-return-in-a-loop-and-a-match.maxon:16:19: Cannot return 'String' from closure whose result is 'Percent'
error E3005: specs/closure-result-inference/error.a-handler-return-in-a-loop-and-a-match.maxon:19:11: Value 4000 is outside the range of 'Percent' (int(0 to 100))
error E3005: specs/closure-result-inference/error.a-handler-return-in-a-loop-and-a-match.maxon:20:17: Cannot return 'bool' from closure whose result is 'Percent'
```

<!-- test: error.a-number-returned-where-the-closure-gives-text -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function word(ok bool) returns String throws Bad
	if not ok then throw Bad.worse
	return "word"
end 'word'

function main() returns ExitCode
	let f = function() gives try word(false) otherwise return 2
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-number-returned-where-the-closure-gives-text.maxon:12:53: Cannot return 'int' from closure whose result is 'String'
```

<!-- test: error.a-nested-closures-return-is-its-own -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias Reader = function() returns Percent

function told(read Reader) returns Percent throws Bad
	if read() == 3 then throw Bad.worse
	return read()
end 'told'

function main() returns ExitCode
	let f = function() gives (function() gives try num(false) otherwise return 4000)()
	let g = function() gives try told(function() gives try num(false) otherwise return 5) otherwise return true
	let h = function() gives try told((function() gives (function() gives try num(false) otherwise return "text"))()) otherwise return 6
	print("{f()} {g()} {h()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-nested-closures-return-is-its-own.maxon:21:70: Value 4000 is outside the range of 'Percent' (int(0 to 100))
error E3005: specs/closure-result-inference/error.a-nested-closures-return-is-its-own.maxon:22:98: Cannot return 'bool' from closure whose result is 'Percent'
error E3005: specs/closure-result-inference/error.a-nested-closures-return-is-its-own.maxon:23:97: Cannot return 'String' from closure whose result is 'Percent'
```

<!-- test: error.a-closure-read-again-holds-its-return -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let c = true
	let f = (function() gives try num(false) otherwise return 4000) if c else (function() gives try num(true) otherwise return 3)
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-closure-read-again-holds-its-return.maxon:15:53: Value 4000 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: error.a-void-return-cannot-admit-a-wide-let -->
```maxon
enum Bad implements Error
	fail
end 'Bad'

function save() throws Bad
	throw Bad.fail
end 'save'

function wrap(consumes a T) uses T returns Array with T where T implements Droppable
	return [a]
end 'wrap'

function named()
	let k = 18446744073709551615
	try save() otherwise return wrap(k)
end 'named'

function take(n Count)
	print("{n}\n")
end 'take'

function main() returns ExitCode
	let k = 18446744073709551615
	let f = function() gives try save() otherwise return wrap(k)
	f()
	let before = 18446744073709551614
	take(before)
	let g = function() gives try save() otherwise return wrap(before)
	g()
	let after = 18446744073709551613
	let h = function() gives try save() otherwise return wrap(after)
	h()
	take(after)
	let valid = 18446744073709551612
	let call = function() gives try save() otherwise return take(valid)
	call()
	return 0
end 'main'
```
```maxoncstderr
error E2011: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:15:10: Integer literal '18446744073709551615' is above i64.max, so it needs an alias whose range admits it: write '18446744073709551615 as <alias>'
error E3005: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:16:23: type mismatch: 'named' declares no return type, so it cannot return a value
error E2011: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:24:10: Integer literal '18446744073709551615' is above i64.max, so it needs an alias whose range admits it: write '18446744073709551615 as <alias>'
error E3005: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:25:55: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E3005: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:29:55: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E3005: specs/closure-result-inference/error.a-void-return-cannot-admit-a-wide-let.maxon:32:55: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
```

<!-- test: error.an-imported-call-in-a-void-return-cannot-admit-a-wide-let -->
```maxon
// --- file: helper/helper.maxon
export function wrap(consumes a T) uses T returns Array with T where T implements Droppable
	return [a]
end 'wrap'

export function take(n Count)
	print("{n}\n")
end 'take'

// --- file: main.maxon
enum Bad implements Error
	fail
end 'Bad'

function save() throws Bad
	throw Bad.fail
end 'save'

function named()
	let k = 18446744073709551615
	try save() otherwise return helper.wrap(k)
end 'named'

function main() returns ExitCode
	let k = 18446744073709551615
	let valid = 18446744073709551614
	helper.take(valid)
	let f = function() gives try save() otherwise return helper.wrap(k)
	f()
	return 0
end 'main'
```
```maxoncstderr
error E2011: specs/closure-result-inference/error.an-imported-call-in-a-void-return-cannot-admit-a-wide-let.maxon:21:10: Integer literal '18446744073709551615' is above i64.max, so it needs an alias whose range admits it: write '18446744073709551615 as <alias>'
error E3005: specs/closure-result-inference/error.an-imported-call-in-a-void-return-cannot-admit-a-wide-let.maxon:22:23: type mismatch: 'named' declares no return type, so it cannot return a value
error E2011: specs/closure-result-inference/error.an-imported-call-in-a-void-return-cannot-admit-a-wide-let.maxon:26:10: Integer literal '18446744073709551615' is above i64.max, so it needs an alias whose range admits it: write '18446744073709551615 as <alias>'
error E3005: specs/closure-result-inference/error.an-imported-call-in-a-void-return-cannot-admit-a-wide-let.maxon:29:62: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
```

<!-- test: error.a-closure-that-gives-nothing-returns-a-value -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function save(ok bool) throws Bad
	if not ok then throw Bad.worse
	print("saved\n")
end 'save'

function main() returns ExitCode
	let f = function() gives try save(false) otherwise return 3
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value.maxon:12:60: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
```

<!-- test: error.a-bare-return-in-a-closure-that-gives-a-value -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias ReadPercent = function() returns Percent

function stated() returns Percent
	let read = (function() gives try num(false) otherwise return) as ReadPercent
	return read()
end 'stated'

function main() returns ExitCode
	let f = function() gives try num(false) otherwise return
	print("{f()} {stated()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3013: specs/closure-result-inference/error.a-bare-return-in-a-closure-that-gives-a-value.maxon:16:56: missing return value: the closure gives 'Percent', so every 'return' in it gives a value of it
error E3013: specs/closure-result-inference/error.a-bare-return-in-a-closure-that-gives-a-value.maxon:21:52: missing return value: the closure gives 'Percent', so every 'return' in it gives a value of it
```

<!-- test: error.a-closure-whose-value-never-comes-returns-from-inside -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function() gives panic("{try num(false) otherwise return 3}")
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/closure-result-inference/error.a-closure-whose-value-never-comes-returns-from-inside.maxon:14:10: the closure's value never comes, so only a 'return' inside it says what the closure gives, and nothing states the type of that: write it, 'function(...) returns T gives ...'
```

<!-- test: error.a-closure-tells-an-error-of-its-value-once -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function handled() returns Percent
	let g = function() gives (try num(false) otherwise 'h'
		let wrong = true as Percent
		return wrong
	end 'h')
	return g()
end 'handled'

function main() returns ExitCode
	let f = function() gives (try num(false) otherwise return 3) + missing
	print("{f()} {handled()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/closure-result-inference/error.a-closure-tells-an-error-of-its-value-once.maxon:15:20: Cannot cast from bool to int
error E2004: specs/closure-result-inference/error.a-closure-tells-an-error-of-its-value-once.maxon:22:65: Undefined variable 'missing'
```

<!-- test: error.an-expected-result-holds-a-fallback-return -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias ReadPercent = function() returns Percent

function run(read ReadPercent) returns Percent
	return read()
end 'run'

function main() returns ExitCode
	print("{run(function() gives try num(false) otherwise return 4000)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.an-expected-result-holds-a-fallback-return.maxon:20:56: Value 4000 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: returns-of-the-closures-result-run -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let late = false
	let f = function() gives try num(false) otherwise return 9
	let g = function() gives try num(false) otherwise 'h'
		if late then return 4
		return 9
	end 'h'
	let h = function() gives 5 if (try num(false) otherwise return 4000) > 3 else 6
	let k = function() returns Percent gives panic("{try num(false) otherwise return 3}")
	print("{f()} {g()} {h()} {k()}\n")
	return 0
end 'main'
```
```stdout
9 9 4000 3
```

<!-- test: a-fallback-return-is-read-as-the-result -->
```maxon
typealias Percent = int(0 to 100)

typealias Op = function(Percent) returns Percent

enum Bad implements Error
	worse
end 'Bad'

function op(ok bool) returns Op throws Bad
	if not ok then throw Bad.worse
	return function(n Percent) gives n
end 'op'

function main() returns ExitCode
	let f = function() gives try op(false) otherwise return function(n) gives n
	print("{f()(5)}\n")
	return 0
end 'main'
```
```stdout
5
```

<!-- test: a-closure-that-gives-nothing-returns-early -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function save(ok bool) throws Bad
	if not ok then throw Bad.worse
	print("saved\n")
end 'save'

function main() returns ExitCode
	let early = function() gives try save(false) otherwise return
	let late = function() gives try save(true) otherwise return
	early()
	late()
	print("done\n")
	return 0
end 'main'
```
```stdout
saved
done
```

<!-- test: a-return-leaves-a-closure-with-what-it-captured-and-made -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function word(ok bool) returns String throws Bad
	if not ok then throw Bad.worse
	return "word"
end 'word'

function same(consumes text String) returns String
	return text
end 'same'

function main() returns ExitCode
	let prefix = "went".clone()
	let others = ["back", "home"]
	let last = ["last"]
	let f = function(few Count) gives same(try word(false) otherwise 'h'
		let made = "{prefix} {others.count()}"
		if made.count() < few then return prefix.clone()
		return made
	end 'h')
	let g = function(ok bool) gives "{try word(ok) otherwise return last.count().toString()}!"
	print("{f(0)} {f(9)} {g(true)} {g(false)} {f(0)}\n")
	return 0
end 'main'
```
```stdout
went 2 went word! 1 went 2
```

<!-- test: a-wide-constant-that-a-closure-gives-and-returns-keeps-its-value -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function check(ok bool) returns bool throws Bad
	if not ok then throw Bad.worse
	return true
end 'check'

function main() returns ExitCode
	let n = 9223372036854775808
	let f = function(ok bool) gives n if (try check(ok) otherwise return n) else 0
	let g = function(ok bool) gives [n] if (try check(ok) otherwise return [n, 1]) else [0]
	print("{f(true)} {f(false)} {g(true).count()} {try g(false).get(0) otherwise 0}\n")
	return 0
end 'main'
```
```stdout
9223372036854775808 9223372036854775808 1 9223372036854775808
```

<!-- test: a-return-inside-async-and-deep-arguments-gives-the-result -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function sum(a Percent, b Percent) returns Percent
	return (a + b) mod 100
end 'sum'

function main() returns ExitCode
	let started = async (function(ok bool) gives try num(ok) otherwise return 8)(false)
	let f = function(ok bool) gives sum(sum(1, b: try num(ok) otherwise return 11), b: 2)
	let g = function(n Percent) gives match n 'n'
		1 gives try num(false) otherwise return 21
		default gives 23 if n == 2 else (try num(false) otherwise return 22)
	end 'n'
	print("{await started} {f(true)} {f(false)} {g(1)} {g(2)} {g(3)}\n")
	return 0
end 'main'
```
```stdout
8 10 11 21 23 22
```

<!-- test: error.a-return-tells-its-own-error-where-the-value-has-one -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function sum(a Percent, b Percent) returns Percent
	return (a + b) mod 100
end 'sum'

function first() returns Percent
	let f = function() gives sum(try num(false) otherwise return absent, b: "text")
	return f()
end 'first'

function second(late bool) returns Percent
	let f = function() gives (try num(false) otherwise 'h'
		if late then return hidden
		return 8
	end 'h') + missing
	return f()
end 'second'

// The function literal has no type by itself, and what the closure gives, which would tell it, is not known: that is no error of it.
function third() returns Percent
	let f = function() gives (try num(false) otherwise return function(n) gives n) + missing
	return f()
end 'third'

function main() returns ExitCode
	print("{first()} {second(true)} {third()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-has-one.maxon:18:27: argument type mismatch for 'b': expected 'Percent', got 'String'
error E2004: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-has-one.maxon:18:63: Undefined variable 'absent'
error E2004: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-has-one.maxon:24:23: Undefined variable 'hidden'
error E2004: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-has-one.maxon:26:13: Undefined variable 'missing'
error E2004: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-has-one.maxon:32:83: Undefined variable 'missing'
```

<!-- test: error.a-return-tells-its-own-error-where-the-value-never-comes -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function() gives panic("{try num(false) otherwise return absent}")
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-never-comes.maxon:14:10: the closure's value never comes, so only a 'return' inside it says what the closure gives, and nothing states the type of that: write it, 'function(...) returns T gives ...'
error E2004: specs/closure-result-inference/error.a-return-tells-its-own-error-where-the-value-never-comes.maxon:14:67: Undefined variable 'absent'
```

<!-- test: error.a-closure-whose-value-never-comes-returns-nothing-from-inside -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias Action = function()

function main() returns ExitCode
	let f = function() gives panic("{try num(false) otherwise return}")
	let g = (function() gives panic("{try num(false) otherwise return}")) as Action
	f()
	g()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/closure-result-inference/error.a-closure-whose-value-never-comes-returns-nothing-from-inside.maxon:16:10: the closure's value never comes, so only a 'return' inside it says what the closure gives, and nothing states the type of that: the 'return' has no value, so write the closure as a value of a function type that returns nothing, '(function(...) gives ...) as Action' with 'typealias Action = function(...)'
```

<!-- test: a-closure-whose-value-never-comes-returns-nothing-as-its-function-type-says -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias Action = function()

function main() returns ExitCode
	let f = (function() gives panic("{try num(false) otherwise return}")) as Action
	f()
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```

<!-- test: error.a-return-that-needs-a-narrowing-in-a-closure -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function main() returns ExitCode
	let f = function(n Count) gives try num(false) otherwise return n
	let g = function(n Count) gives try num(false) otherwise return try n as Percent otherwise 100
	print("{f(3)} {g(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/closure-result-inference/error.a-return-that-needs-a-narrowing-in-a-closure.maxon:14:66: the value may not fit Percent (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-closures-value-of-another-type-names-no-declaration -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias Read = function() returns Percent

type Shape
	export var sides as Percent
end 'Shape'

function main() returns ExitCode
	let read = (function() gives "text") as Read
	let stated = function() returns Percent gives true
	let made = function() returns Shape gives function(n Percent) gives n
	print("{read()} {stated()} {made().sides}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-closures-value-of-another-type-names-no-declaration.maxon:20:31: Cannot return 'String' from closure whose result is 'Percent'
error E3005: specs/closure-result-inference/error.a-closures-value-of-another-type-names-no-declaration.maxon:21:48: Cannot return 'bool' from closure whose result is 'Percent'
error E3005: specs/closure-result-inference/error.a-closures-value-of-another-type-names-no-declaration.maxon:22:44: Cannot return 'function' from closure whose result is 'Shape': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function saved(ok bool) throws Bad
	if not ok then throw Bad.worse
	print("saved\n")
end 'saved'

typealias Action = function(bool)

function main() returns ExitCode
	let c = function(ok bool) gives try saved(ok) otherwise return Saving.failed
	let d = function(ok bool) gives try saved(ok) otherwise return Array.create(0)
	let e = (function(ok bool) gives 3 if ok else 4) as Action
	let f = (function(ok bool) gives Saving.failed) as Action
	let g = function(ok bool) gives try saved(ok) otherwise return absent
	c(true)
	d(true)
	e(true)
	f(true)
	g(true)
	return 0
end 'main'

union Saving uses T
	saved(value T)
	failed
end 'Saving'
```
```maxoncstderr
error E3005: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own.maxon:14:72: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E3005: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own.maxon:15:71: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E3005: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own.maxon:16:37: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E3005: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own.maxon:17:42: type mismatch: the closure gives nothing, so it cannot return a value: call something that returns nothing, leave with a 'return' that has no value, or give the closure a result
error E2004: specs/closure-result-inference/error.a-closure-that-gives-nothing-returns-a-value-of-no-type-of-its-own.maxon:18:65: Undefined variable 'absent'
```

<!-- test: a-closure-that-gives-nothing-returns-a-call-that-gives-nothing -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function saved(ok bool) throws Bad
	if not ok then throw Bad.worse
	print("saved\n")
end 'saved'

function stop(ok bool)
	if not ok then print("stopped\n")
end 'stop'

function main() returns ExitCode
	let c = function(ok bool) gives try saved(ok) otherwise return stop(ok)
	let d = function(ok bool) gives try saved(ok) otherwise return panic("never")
	c(false)
	d(true)
	return 0
end 'main'
```
```stdout
stopped
saved
```

<!-- test: a-closure-that-gives-nothing-handles-a-failure-as-a-statement-does -->
```maxon
enum Bad implements Error
	worse
end 'Bad'

function saved(ok bool) throws Bad
	if not ok then throw Bad.worse
	print("saved\n")
end 'saved'

function names(ok bool) returns StringArray throws Bad
	if not ok then throw Bad.worse
	return ["a".clone(), "b".clone()]
end 'names'

typealias Action = function(bool)

function twice(act Action)
	act(true)
	act(false)
end 'twice'

function main() returns ExitCode
	let ignored = function(ok bool) gives try saved(ok) otherwise ignore
	let told = function(ok bool) gives try saved(ok) otherwise (e) 'told'
		print("failed: {e}\n")
	end 'told'
	let early = function(ok bool) gives try saved(ok) otherwise 'early'
		if not ok then return try saved(ok) otherwise ignore
		print("not reached\n")
	end 'early'
	twice(ignored)
	twice(told)
	twice(early)
	twice(function(ok bool) gives try saved(ok) otherwise ignore)
	twice(function(ok bool) gives try names(ok) otherwise ignore)
	twice(function(ok) gives try names(ok) otherwise 'none'
		print("no names\n")
	end 'none')
	return 0
end 'main'
```
```stdout
saved
saved
failed: worse
saved
saved
no names
```

<!-- test: error.a-closure-whose-value-is-wanted-gives-one-on-a-failure -->
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

typealias Read = function(bool) returns Percent

function ignored() returns Percent
	let f = function(ok bool) gives try num(ok) otherwise ignore
	return f(true)
end 'ignored'

function told() returns Percent
	let f = function(ok bool) gives try num(ok) otherwise 'failed'
		print("failed\n")
	end 'failed'
	return f(true)
end 'told'

function stated() returns Percent
	let f = (function(ok bool) gives try num(ok) otherwise ignore) as Read
	return f(true)
end 'stated'

function inside()
	let f = function(ok bool) gives print("{try num(ok) otherwise ignore}\n")
	f(true)
end 'inside'

function main() returns ExitCode
	print("{ignored()} {told()} {stated()}\n")
	inside()
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/closure-result-inference/error.a-closure-whose-value-is-wanted-gives-one-on-a-failure.maxon:16:34: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
error E3059: specs/closure-result-inference/error.a-closure-whose-value-is-wanted-gives-one-on-a-failure.maxon:21:34: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
error E3059: specs/closure-result-inference/error.a-closure-whose-value-is-wanted-gives-one-on-a-failure.maxon:28:35: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
error E3059: specs/closure-result-inference/error.a-closure-whose-value-is-wanted-gives-one-on-a-failure.maxon:33:42: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
```

<!-- test: error.a-return-that-ignores-its-failure-gives-no-value-where-the-closure-gives-one -->
A `try` that ignores its failure has no value to return, in a closure that names no result as in one that writes it.
```maxon
typealias Percent = int(0 to 100)

enum Bad implements Error
	worse
end 'Bad'

function num(ok bool) returns Percent throws Bad
	if not ok then throw Bad.worse
	return 7
end 'num'

function inferred() returns Percent
	let f = function() gives try num(false) otherwise return try num(true) otherwise ignore
	return f()
end 'inferred'

function written() returns Percent
	let f = function() returns Percent gives try num(false) otherwise return try num(true) otherwise ignore
	return f()
end 'written'

function main() returns ExitCode
	print("{inferred()} {written()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3059: <fragment>:14:59: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
error E3059: <fragment>:19:75: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
```
