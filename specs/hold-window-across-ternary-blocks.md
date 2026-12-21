---
feature: hold-window-across-ternary-blocks
status: experimental
keywords: [borrow, clone, ternary, short-circuit, block order, range check]
category: memory
---

# What the arm of a ternary does is judged in the order control flows through it

## Documentation

A ternary whose true arm contains control flow (an `and`, an `or`, a nested ternary) is several blocks, and the
compiler creates the arm's blocks before the ternary's own, so the order they were created in is not the order
control reaches them. What the arm does still counts where control puts it: a `clear` in the arm leaves a copy made
before the ternary intact, an arm that only reads leaves a borrowed element where it was, and a `try` on a ranged
cast in the arm's right operand stops the program before the arm uses the value.

## Tests

<!-- test: a-clear-inside-a-short-circuit-arm-of-a-ternary-ends-the-hold -->
`clearsAndAnswers` runs only in the right operand of the `and` that is the ternary's true arm. The element `s`
was copied out before the ternary and is printed after it: the `clear` in the arm does not reach the copy.

```maxon
typealias StringArray = Array with String

function clearsAndAnswers(mutates arr StringArray) returns bool
	arr.clear()
	return true
end 'clearsAndAnswers'

function pick(mutates arr StringArray, flag bool) returns String
	let s = (try arr.get(0) otherwise "").clone()
	let both = (flag and clearsAndAnswers(arr)) if flag else false
	if both 'cleared'
		return "{s} cleared"
	end 'cleared'
	return "{s} kept"
end 'pick'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = pick(arr, flag: arr.count() == 1)
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42 cleared] 0
```

<!-- test: a-ternary-arm-that-releases-nothing-leaves-the-read-uncounted-and-correct -->
The control: the arm's right operand only reads the array, so the borrowed element is still there after the ternary
and the program prints it.

```maxon
typealias StringArray = Array with String

function readsOnly(arr StringArray) returns bool
	return arr.count() == 1
end 'readsOnly'

function pick(arr StringArray, flag bool) returns String
	let s = try arr.get(0) otherwise ""
	let both = (flag and readsOnly(arr)) if flag else false
	if both 'seen'
		return "{s} seen"
	end 'seen'
	return "{s} missed"
end 'pick'

function main() returns ExitCode
	let arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = pick(arr, flag: arr.count() == 1)
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42 seen] 1
```

<!-- test: a-range-check-inside-a-short-circuit-arm-stays-in-front-of-its-value -->
The `and` that is the ternary's true arm has four reads of `label.text` in its left operand and a ranged cast in
its right one. The cast's `try` sits in the right operand's block, in front of the operation that spends the value.
Nothing is out of range, so the program prints its answer.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Octet = int(0 to 255)

type Label
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

function choose(label Label, wide Integer, flag bool) returns Integer
	let r = ((try label.text.byteLength() + label.text.byteLength() + label.text.byteLength() + label.text.byteLength() otherwise panic("out of range")) > 0 and (try (wide + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1) as Octet otherwise panic("out of range")) > 3) if flag else false
	return 1 if r else 0
end 'choose'

function main() returns ExitCode
	let label = Label.create("a label long enough for the heap allocation path {40 + 2}")
	let ok = choose(label, wide: 100, flag: label.text.byteLength() > 0)
	print("ok {ok}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok 1
```

<!-- test: the-range-check-in-a-short-circuit-arm-still-fails -->
The same shape with a value past the range: the cast's `try` is in front of its value, so the program stops at the
cast's `otherwise` instead of running on.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Octet = int(0 to 255)

type Label
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

function choose(label Label, wide Integer, flag bool) returns Integer
	let r = ((try label.text.byteLength() + label.text.byteLength() + label.text.byteLength() + label.text.byteLength() otherwise panic("out of range")) > 0 and (try (wide + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1) as Octet otherwise panic("out of range")) > 3) if flag else false
	return 1 if r else 0
end 'choose'

function main() returns ExitCode
	let label = Label.create("a label long enough for the heap allocation path {40 + 2}")
	let ok = choose(label, wide: 300, flag: label.text.byteLength() > 0)
	print("ok {ok}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at the-range-check-in-a-short-circuit-arm-still-fails.test:15: out of range
```
