---
feature: for-range-bound-mutation
status: experimental
keywords: [for, range, to, upto, bounds, mutation, live-count]
category: control-flow
---

## Documentation

# Mutating a range bound's variable inside the loop

A counted `for i in <lo> to|upto <hi>` evaluates **both** bounds once, before the loop is
entered, and the loop variable is the counter itself. Assigning to a variable that supplied
either bound is therefore an ordinary write: it cannot change how many times the loop runs,
and the loop must not refuse it.

```text
function demo()
	var n = 0 as Count
	for i in n upto 3 'l'      // runs 3 times whatever the body does to `n`
		n = n + 1
	end 'l'
end 'demo'
```

The ARRAY form differs: the loop borrows the array while the body runs, so a body that pushes to it, clears
it, passes it `mutates` or rebinds its variable is refused (`E3186`), and one that moves it away leaves the
loop a moved source (`E3102`). Loop over a copy, `for x in arr.clone()`, to change the array in the body.

## Tests

<!-- test: range-start-bound-mutated-in-body -->
The START bound's variable is writable in the body — it was snapshotted into the preheader.
```maxon
function main() returns ExitCode
	var n = 0 as Count
	var total = 0 as Count
	for i in n upto 3 'l'
		n = n + 1
		total = total + i
	end 'l'
	return total as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: range-end-bound-mutated-in-body -->
The END bound's variable is writable too, and the loop still runs the snapshotted number of
times rather than chasing the growing bound.
```maxon
function main() returns ExitCode
	var n = 3 as Count
	var total = 0 as Count
	for i in 0 upto n 'l'
		n = n + 1
		total = total + i
	end 'l'
	return total as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: inclusive-range-start-bound-mutated-in-body -->
The same for `to`, whose upper bound is inclusive.
```maxon
function main() returns ExitCode
	var n = 1 as Count
	var total = 0 as Count
	for i in n to 3 'l'
		n = n + 1
		total = total + i
	end 'l'
	return total as ExitCode
end 'main'
```
```exitcode
6
```

<!-- test: range-bound-write-takes-effect -->
The write is not merely permitted, it happens: `n` is 1 at the loop's start (so the loop runs
1, 2, 3) and 31 after three trips.
```maxon
function main() returns ExitCode
	var n = 1 as Count
	var total = 0 as Count
	for i in n upto 4 'l'
		n = n + 10
		total = total + i
	end 'l'
	return (total + n) as ExitCode
end 'main'
```
```exitcode
37
```

<!-- test: error.array-source-push-in-body-is-refused -->
An ARRAY source is borrowed by the loop while the body runs, so a push in the body, here on one arm of
an `if`, is refused where it is written, E3186.
```maxon
typealias Labels = Array with String

function main() returns ExitCode
	var arr = Labels.create(0)
	arr.push("growing element number {40 + 2}")
	for s in arr 'l'
		if arr.count() < 3 'grow'
			arr.push("growing element number {arr.count() + 40}")
		end 'grow'
		print("{s} {s.byteLength()}\n")
	end 'l'
	print("count={arr.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:9:4: 'arr' is borrowed by the enclosing loop over 'arr', which lends its elements while the body runs; loop over a copy: 'for x in arr.clone()', or change it after the loop
```

<!-- test: error.array-moved-into-a-holder-is-refused-as-the-loop-source -->
A `Holder` takes the array the loop walks, so the loop's source is a use of a moved value, E3102.
```maxon
typealias Tally = int(0 to i64.max)

typealias Words = Array with String

type Holder
	var items as Words

	static function create(consumes items Words) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		for i in 0 upto 300 'g'
			items.push("holder-filler-{i}-pppppppppppppppp")
		end 'g'
		items.clear()
	end 'grow'
end 'Holder'

function main() returns ExitCode
	let arr = ["first-{1}", "second-{2}", "third-{3}"]
	var h = Holder.create(arr)
	var seen = 0 as Tally
	for x in arr 'each'
		h.grow()
		print("x.len={x.byteLength()}\n")
		print("x={x}\n")
		seen = try seen + 1 otherwise panic("out of range")
	end 'each'
	print("done seen={seen} arrCount={arr.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:11: use of moved value 'arr': its ownership moved to parameter 'items'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.array-cleared-by-a-callee-in-body-is-refused -->
A callee that clears the array the loop walks is refused where the array is passed `mutates`, since the loop
borrows it while the body runs.
```maxon
typealias Lines = Array with String

function wipe(mutates pending Lines)
	pending.clear()
end 'wipe'

function main() returns ExitCode
	var pending = Lines.create(0)
	pending.push("hello world this is a long string for heap allocation {40 + 2}")
	for it in pending 'scan'
		wipe(pending)
		print("{it.byteLength()} [{it}]\n")
	end 'scan'
	print("{pending.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:12:8: 'pending' is borrowed by the enclosing loop over 'pending', which lends its elements while the body runs; loop over a copy: 'for x in pending.clone()', or change it after the loop
```

<!-- test: error.array-rebound-in-body-is-refused -->
Rebinding the variable the loop walks is refused where it is written, since the loop borrows the array
while the body runs.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function main() returns ExitCode
	var numbers = IntegerArray.create(0)
	numbers.push(1)
	numbers.push(2)
	var t = 0 as Integer
	for n in numbers 'l'
		numbers = IntegerArray.create(0)
		t = try t + n otherwise panic("out of range")
	end 'l'
	print("{t} {numbers.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:12:3: 'numbers' is borrowed by the enclosing loop over 'numbers', which lends its elements while the body runs; loop over a copy: 'for x in numbers.clone()', or change it after the loop
```
