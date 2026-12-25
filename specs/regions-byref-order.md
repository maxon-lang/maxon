---
feature: regions-byref-order
status: experimental
keywords: [by-reference, overlap, E3186, order, ternary, async, closure, field cell]
category: semantics
---

# Argument overlap follows evaluation order

## Documentation

Operands of one statement are evaluated left to right. An operand that reads a place into a value of its own, `label.byteLength()`
or `label.clone()`, is finished before a later operand's `mutates` access to the place begins: it keeps what the place held
then, and the later write does not reach it. A ternary condition that wraps the writing call, a receiver call, a match
subject, a message operand and a service factory operand are operands in this order too, and only the taken arm of a ternary
runs. An operand that comes after the writing call reads what it wrote.

E3186 refuses what such a value cannot protect: a plain argument that names the place and is still borrowed when an enclosing
or nested call writes it, one local passed to two positions of a call of which one is `mutates`, a field passed beside its own
record, and the target of an assignment that its own value hands by reference. A different field of one record is a place of
its own, and a copy made by `.clone()` is a value, so both may stand beside a `mutates` position. A parameter only lends its
value, so binding it to a `var` or a `let` is `E3900`, and binding or assigning a local moves it, so its next read is `E3102`.

## Tests

<!-- test: constructor-argument-before -->
A constructor takes the local and the by-reference call's result. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let p = PA.build(label, second: put(label))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/constructor-argument-before.maxon:23:38: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: constructor-argument-after -->
A constructor takes the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let p = PB.build(put(label), second: label)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: union-literal-argument-before -->
A union literal takes a copy of the local and the by-reference call's result. The copy is read before the write, so the payload keeps the old text while the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

union UA
	two(first String, second Tally)
	none
end 'UA'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let u = UA.two(label.clone(), second: put(label))
	match u 'u'
		two(first, second) then print("{first} {second} {label}\n")
		none then break
	end 'u'
	return 0
end 'main'
```
```stdout
original 1 new
```
```exitcode
0
```

<!-- test: union-literal-argument-after -->
A union literal takes the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

union UB
	two(first Tally, second String)
	none
end 'UB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let u = UB.two(put(label), second: label)
	var total = 0 as Tally
	match u 'u'
		two(first, second) then total = two(second, k: first)
		none then break
	end 'u'
	keep(u)
	if total != 9 then return 1
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: tuple-literal-element-before -->
A tuple literal holds a copy of the local and the by-reference call's result. The copy is read before the write, so the tuple keeps the old text while the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let t = (label.clone(), put(label))
	print("{t.0} {t.1} {label}\n")
	return 0
end 'main'
```
```stdout
original 1 new
```
```exitcode
0
```

<!-- test: tuple-literal-element-after -->
A tuple literal holds the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let t = (put(label), label)
	keep(t)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: call-argument-before -->
A call takes the local and the by-reference call's result. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/call-argument-before.maxon:18:28: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: call-argument-after -->
A call takes the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(put(label), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: call-field-read-after -->
A call takes a field read of the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let k = sum(put(label), b: label.byteLength() as Tally)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: method-argument-before -->
A method call takes the local and the by-reference call's result as arguments. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	var h = Holder.create()
	let k = h.mix(label, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/method-argument-before.maxon:32:30: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: method-argument-after -->
A method call takes the local and the by-reference call's result as arguments. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let h = Holder.create()
	let k = h.mix2(put(label), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: async-argument-before -->
An `async` call takes the local and the by-reference call's result. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two3(text String, k Tally) returns Tally
	sleep(1)
	return try k + (text.byteLength() as Tally) otherwise panic("out of range")
end 'two3'

function main() returns ExitCode
	var label = "original"
	let promise = async two3(label, k: put(label))
	let k = await promise
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/async-argument-before.maxon:19:41: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: async-argument-after -->
An `async` call takes the local and the by-reference call's result. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two4(k Tally, text String) returns Tally
	sleep(1)
	return try k + (text.byteLength() as Tally) otherwise panic("out of range")
end 'two4'

function main() returns ExitCode
	var label = "original"
	let promise = async two4(put(label), text: label)
	let k = await promise
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: field-cell-two-levels-before -->
A two-level field cell is handed by reference and the same path read by another operand. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type Wrapper
	export var h as Holder

	static function create() returns Self
		return Self{h: Holder.create()}
	end 'create'
end 'Wrapper'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var w = Wrapper.create()
	let p = PA.build(w.h.f, second: put(w.h.f))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/field-cell-two-levels-before.maxon:48:42: 'w.h.f' is borrowed by the argument 'w.h.f', which the enclosing call holds while this runs; pass a copy: 'w.h.f.clone()', or compute this first into a variable
```

<!-- test: field-cell-two-levels-after -->
A two-level field cell is handed by reference and the same path read by another operand. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type Wrapper
	export var h as Holder

	static function create() returns Self
		return Self{h: Holder.create()}
	end 'create'
end 'Wrapper'

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var w = Wrapper.create()
	let p = PB.build(put(w.h.f), second: w.h.f)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-condition-before -->
A ternary wrapping the call has a condition reading the local. The condition reads the old text, 8 bytes, so the arm that writes runs and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let k = put(label) if label.byteLength() > 3 else 0
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: ternary-condition-after -->
A ternary wrapping the call has a condition reading the local. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = label.byteLength() as Tally if put(label) > 0 else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-two-levels-before -->
A ternary wraps a ternary that wraps the call, and the read sits in the outer condition. The condition reads the old text, so the call runs and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let k = (put(label) if label.byteLength() > 3 else 0) if label.byteLength() > 3 else 1
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: ternary-two-levels-after -->
A ternary wraps a ternary that wraps the call. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = label.byteLength() as Tally if (1 if put(label) > 0 else 0) > 0 else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-three-levels-before -->
Three nested ternaries, the read in the outermost condition. The condition reads the old text, so the call runs and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let k = ((put(label) if true else 0) if true else 0) if label.byteLength() > 3 else 0
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: ternary-three-levels-after -->
Three nested ternaries, the read in the outermost condition. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = label.byteLength() as Tally if (1 if (1 if put(label) > 0 else 0) > 0 else 0) > 0 else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-in-an-enclosing-call-before -->
A ternary condition is an argument of the call beside the argument that reads the local. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: 0 if put(label) > 0 else 1)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/ternary-in-an-enclosing-call-before.maxon:18:33: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: ternary-in-an-enclosing-call-after -->
A ternary condition is an argument of the call beside the argument that reads the local. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(0 if put(label) > 0 else 1, text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-chained-else-arm-before -->
The inner ternary sits in the outer one's else arm and the outer then arm reads the local beside the call. Only the taken arm runs, so the then arm reads the local and the call never writes it.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally) returns bool
	n = try n + 1 otherwise panic("out of range")
	return true
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let flag = n > 3
	let k = n if flag else 7 if bump(n) else 0
	print("{k} {n}\n")
	return 0
end 'main'
```
```stdout
5 5
```
```exitcode
0
```

<!-- test: ternary-chained-else-arm-then-arm-after -->
The call is in the outer condition and the chained ternary is in the else arm, so every read in the arms runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally) returns bool
	n = try n + 1 otherwise panic("out of range")
	return true
end 'bump'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var n = 5 as Tally
	let flag = n > 3
	let k = n if bump(n) else 7 if flag else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: ternary-arms-before -->
The arm that reads the local and the arm that writes it are operands of one statement. The condition takes the writing arm, so the call writes the local and the reading arm never runs.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function main() returns ExitCode
	var label = "original"
	let flag = label.byteLength() > 100
	let k = wrap(label.byteLength() as Tally) if flag else put(label)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: ternary-arms-after -->
The arms of a ternary count in order: the arm that reads the local runs beside the arm that writes it. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function main() returns ExitCode
	var label = "original"
	let flag = label.byteLength() > 3
	let k = put(label) if flag else wrap(label.byteLength() as Tally)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: nested-inner-call-writes-before -->
The inner call writes and the outer call reads. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: wrap(put(label)))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/nested-inner-call-writes-before.maxon:22:33: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: nested-inner-call-writes-after -->
The inner call writes and the outer call reads. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(wrap(put(label)), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: nested-three-deep-writes-before -->
The innermost of three calls writes. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: wrap(wrap(wrap(put(label)))))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/nested-three-deep-writes-before.maxon:22:43: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: nested-three-deep-writes-after -->
The innermost of three calls writes. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(wrap(wrap(wrap(put(label)))), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: nested-outer-call-writes -->
The writing call reads the local in its own later operand. The operand reads the old text, 8 bytes, before the call writes the new one.

```maxon
typealias Tally = int(0 to u64.max)

function putK(mutates text String, k Tally) returns Tally
	text = "new"
	return k
end 'putK'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function main() returns ExitCode
	var label = "original"
	let k = putK(label, k: rd(label))
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
8 new
```
```exitcode
0
```

<!-- test: nested-writing-call-then-read -->
The writing call is an operand of a call that reads the local afterwards.

```maxon
typealias Tally = int(0 to u64.max)

function putK2(k Tally, mutates text String) returns Tally
	text = "replaced"
	return k
end 'putK2'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(putK2(wrap(1), text: label), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: sibling-by-reference-calls-before -->
Two sibling calls rewrite the local while an enclosing call also holds it as a plain argument. The plain argument is still borrowed when the sibling calls write the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: sum(put(label), b: put(label)))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:22:32: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
error E3186: <fragment>:22:47: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: sibling-by-reference-calls-after -->
Two sibling calls rewrite the local, with another read around them. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(sum(put(label), b: put(label)), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: sibling-by-reference-calls-alone -->
Two sibling calls rewrite the local and nothing else reads it: each lends the cell for its own call.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let k = sum(put(label), b: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: inner-call-writes-while-the-outer-lends -->
The inner call rewrites the local while the outer call holds its cell.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function putK(mutates text String, k Tally) returns Tally
	text = "replaced"
	return k
end 'putK'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = putK(label, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/inner-call-writes-while-the-outer-lends.maxon:19:29: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: read-between-sibling-writes -->
A read between two sibling writes of the local sees the first write and not the second: the first call writes 3 bytes, the read counts them, the second call writes again.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function sum3(a Tally, b Tally, c Tally) returns Tally
	return try a + b + c otherwise panic("out of range")
end 'sum3'

function main() returns ExitCode
	var label = "original"
	let k = sum3(put(label), b: rd(label), c: put(label))
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
5 new
```
```exitcode
0
```

<!-- test: match-subject-before -->
A match subject takes a copy of the local and then the by-reference call's result. The copy is read before the write, so the payload keeps the old text while the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

union UA
	two(first String, second Tally)
	none
end 'UA'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	match UA.two(label.clone(), second: put(label)) 'subject'
		two(first, second) then print("{first} {second} {label}\n")
		none then break
	end 'subject'
	return 0
end 'main'
```
```stdout
original 1 new
```
```exitcode
0
```

<!-- test: match-subject-after -->
A match subject rewrites the local and then reads it.

```maxon
typealias Tally = int(0 to u64.max)

union UB
	two(first Tally, second String)
	none
end 'UB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	var total = 0 as Tally
	match UB.two(put(label), second: label) 'subject'
		two(first, second) then total = two(second, k: first)
		none then break
	end 'subject'
	if total != 9 then return 1
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: alias-let-before -->
An alias of the local through a `let` is read before the write: it is another binding, not the cell.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let alias = label.clone()
	let k = two(alias, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: record-alias-sibling-field-before -->
A second name for the record of a field cell is not the cell's local, and the hold on `h2.f` keeps the old string alive across the write of `h.f`.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function mix(mutates h Holder) returns PA
	let h2 = h.clone()
	return PA.build(h2.f, second: put(h.f))
end 'mix'

function main() returns ExitCode
	var h = Holder.create()
	let p = mix(h)
	keep(p)
	print("{p.first}\n")
	return 0
end 'main'
```
```stdout
original
```
```exitcode
0
```

<!-- test: alias-let-after -->
An alias of the local through a `let` is read after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let alias = label.clone()
	let k = two2(put(label), text: alias)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: two-locals-one-rewritten -->
Two locals: one is read first, the other rewritten.

```maxon
typealias Tally = int(0 to u64.max)

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	let label = "original"
	var other = "other"
	let p = PA.build(label, second: put(other))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: two-locals-read-before-each-write -->
One local is read before it is written, another is written between the reads, and the first is written last. The read counts the old text, 8 bytes, and each local holds the new text after the statement.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function sum3(a Tally, b Tally, c Tally) returns Tally
	return try a + b + c otherwise panic("out of range")
end 'sum3'

function main() returns ExitCode
	var label = "original"
	var other = "other"
	let k = sum3(rd(label), b: put(other), c: put(label))
	print("{k} {label} {other}\n")
	return 0
end 'main'
```
```stdout
10 new new
```
```exitcode
0
```

<!-- test: field-cell-before -->
A field of a local is handed by reference and the same field read by another operand. The read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var h = Holder.create()
	let p = PA.build(h.f, second: put(h.f))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/field-cell-before.maxon:40:38: 'h.f' is borrowed by the argument 'h.f', which the enclosing call holds while this runs; pass a copy: 'h.f.clone()', or compute this first into a variable
```

<!-- test: field-cell-after -->
A field of a local is handed by reference and the same field read by another operand. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var h = Holder.create()
	let p = PB.build(put(h.f), second: h.f)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: field-cell-two-levels-sibling-read-before -->
A field two levels down is handed by reference and another field of the same inner record is read by an earlier operand. The other field is a place of its own: its text is read before the write and it is not written.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type Wrapper
	export var h as Holder

	static function create() returns Self
		return Self{h: Holder.create()}
	end 'create'
end 'Wrapper'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var w = Wrapper.create()
	let p = PA.build(w.h.g, second: put(w.h.f))
	print("{p.first} {p.second} {w.h.f} {w.h.g}\n")
	return 0
end 'main'
```
```stdout
other 1 new other
```
```exitcode
0
```

<!-- test: field-cell-two-levels-whole-root-read-before -->
A two-level field cell is handed by reference and the whole root is read before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type Wrapper
	export var h as Holder

	static function create() returns Self
		return Self{h: Holder.create()}
	end 'create'
end 'Wrapper'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function useW(w Wrapper, k Tally) returns Tally
	return try k + (w.h.f.byteLength() as Tally) otherwise panic("out of range")
end 'useW'

function main() returns ExitCode
	var w = Wrapper.create()
	let k = useW(w, k: put(w.h.f))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/field-cell-two-levels-whole-root-read-before.maxon:43:29: 'w.h.f' is borrowed by the argument 'w', which the enclosing call holds while this runs; pass a copy: 'w.clone()', or compute this first into a variable
```

<!-- test: field-cell-sibling-read-after -->
A field is handed by reference and a sibling field read after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var h = Holder.create()
	let p = PB.build(put(h.f), second: h.g)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: field-cell-sibling-read-before -->
A field is handed by reference and a sibling field is read by an earlier operand. The sibling is a place of its own: its text is read before the write and it is not written.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let p = PA.build(h.g, second: put(h.f))
	print("{p.first} {p.second} {h.f} {h.g}\n")
	return 0
end 'main'
```
```stdout
other 1 new other
```
```exitcode
0
```

<!-- test: field-cell-whole-record-before -->
A field is handed by reference and the whole record read before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function useH(h Holder, k Tally) returns Tally
	return try k + (h.f.byteLength() as Tally) otherwise panic("out of range")
end 'useH'

function main() returns ExitCode
	var h = Holder.create()
	let k = useH(h, k: put(h.f))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/field-cell-whole-record-before.maxon:35:27: 'h.f' is borrowed by the argument 'h', which the enclosing call holds while this runs; pass a copy: 'h.clone()', or compute this first into a variable
```

<!-- test: field-cell-whole-record-after -->
A field is handed by reference and the whole record read after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function useH2(k Tally, h Holder) returns Tally
	return try k + (h.f.byteLength() as Tally) otherwise panic("out of range")
end 'useH2'

function main() returns ExitCode
	var h = Holder.create()
	let k = useH2(put(h.f), h: h)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: field-cell-ternary-before -->
A ternary condition reads the field its arm hands by reference. The condition reads the old text, 8 bytes, so the arm that writes runs and the field holds the new text.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let k = put(h.f) if h.f.byteLength() > 3 else 0
	print("{k} {h.f}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: field-cell-ternary-after -->
A ternary condition reads the field its arm hands by reference. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var h = Holder.create()
	let k = h.f.byteLength() as Tally if put(h.f) > 0 else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: field-cell-twice-between -->
A read of the field between two writes of it sees the first write and not the second: the first call writes 3 bytes, the read counts them, the second call writes again.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function sum3(a Tally, b Tally, c Tally) returns Tally
	return try a + b + c otherwise panic("out of range")
end 'sum3'

function main() returns ExitCode
	var h = Holder.create()
	let k = sum3(put(h.f), b: rd(h.f), c: put(h.f))
	print("{k} {h.f}\n")
	return 0
end 'main'
```
```stdout
5 new
```
```exitcode
0
```

<!-- test: write-between-reads -->
A read before a write and a read after it in one statement each see their own text: the one before counts the old 8 bytes, the one after counts the 3 the call wrote.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function sum3(a Tally, b Tally, c Tally) returns Tally
	return try a + b + c otherwise panic("out of range")
end 'sum3'

function main() returns ExitCode
	var label = "original"
	let k = sum3(rd(label), b: put(label), c: label.byteLength() as Tally)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
12 new
```
```exitcode
0
```

<!-- test: write-then-two-reads -->
Two reads after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function keep(_ T) uses T
end 'keep'

function sum3(a Tally, b Tally, c Tally) returns Tally
	return try a + b + c otherwise panic("out of range")
end 'sum3'

function main() returns ExitCode
	var label = "original"
	let k = sum3(put(label), b: label.byteLength() as Tally, c: rd(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: write-then-read-inside-a-later-call -->
A read after the write, inside the nested call of a later operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let k = sum(put(label), b: wrap(rd(label)))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: two-writes-two-reads-after -->
Two writes of the same local, then reads.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function keep(_ T) uses T
end 'keep'

function mix4(a Tally, b Tally, c Tally, d Tally) returns Tally
	return try a + b + c + d otherwise panic("out of range")
end 'mix4'

function main() returns ExitCode
	var label = "original"
	let k = mix4(put(label), b: put(label), c: label.byteLength() as Tally, d: rd(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: a-copy-returned-by-an-operand-is-read-before-the-write -->
An operand returns a copy of the local's text and a later operand writes the local. The copy is read before the write, so the result keeps the old text while the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function id(text String) returns String
	return text.clone()
end 'id'

function main() returns ExitCode
	var label = "original"
	let p = PA.build(id(label), second: put(label))
	print("{p.first} {p.second} {label}\n")
	return 0
end 'main'
```
```stdout
original 1 new
```
```exitcode
0
```

<!-- test: returned-alias-after -->
An operand returns the local's own value. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function id(text String) returns String
	return text.clone()
end 'id'

function main() returns ExitCode
	var label = "original"
	let p = PB.build(put(label), second: id(label))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: returned-alias-kept-and-rewritten -->
The alias of the new value is kept and the local rewritten later.

```maxon
typealias Tally = int(0 to u64.max)

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function id(text String) returns String
	return text.clone()
end 'id'

function main() returns ExitCode
	var label = "original"
	let p = PB.build(put(label), second: id(label))
	keep(p)
	let k = put(label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: return-statement-after -->
A return whose operands write and then read the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function early() returns Tally
	var label = "original"
	return two2(put(label), text: label)
end 'early'

function main() returns ExitCode
	let r = early()
	keep(r)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: return-statement-before -->
A return whose operands read and then write the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function early() returns Tally
	var label = "original"
	return two(label, k: put(label))
end 'early'

function main() returns ExitCode
	let r = early()
	keep(r)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/return-statement-before.maxon:18:27: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: if-condition-after -->
An if condition that writes and then reads the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	if two2(put(label), text: label) > 100 'cond'
		print("big\n")
	end 'cond'
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: if-condition-before -->
An if condition that reads and then writes the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	if two(label, k: put(label)) > 100 'cond'
		print("big\n")
	end 'cond'
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/if-condition-before.maxon:15:23: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: while-condition-after -->
A while condition that writes and then reads the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	while two2(put(label), text: label) > 100 'cond'
		print("big\n")
	end 'cond'
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: if-body-reads-after-the-condition -->
The write is in the condition, the read in the body: a different statement.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	if put(label) > 0 'cond'
		print("{label}\n")
	end 'cond'
	print("ok\n")
	return 0
end 'main'
```
```stdout
replaced
ok
```
```exitcode
0
```

<!-- test: async-split-await -->
An `async` started in one statement, the local read beside the await of another statement.

```maxon
typealias Tally = int(0 to u64.max)

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function slow(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 0
end 'slow'

function main() returns ExitCode
	var label = "original"
	let promise = async slow(label)
	let k = two2(await promise, text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: async-start-reads-before-the-wait -->
An `async` whose later operand reads the local.

```maxon
typealias Tally = int(0 to u64.max)

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function two3(text String, k Tally) returns Tally
	sleep(1)
	return try k + (text.byteLength() as Tally) otherwise panic("out of range")
end 'two3'

function main() returns ExitCode
	let label = "original"
	let promise = async two3(label, k: wrap(label.byteLength() as Tally))
	let k = await promise
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: async-holds-the-cell-by-reference -->
The `async` call hands the local by reference, and a reading operand precedes it in the statement. The operand reads the old text, 8 bytes, and the coroutine writes the new one.

```maxon
typealias Tally = int(0 to u64.max)

function slow2(k Tally, mutates text String) returns Tally
	sleep(1)
	text = "new"
	return k
end 'slow2'

function main() returns ExitCode
	var label = "original"
	let promise = async slow2(label.byteLength() as Tally, text: label)
	let k = await promise
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
8 new
```
```exitcode
0
```

<!-- test: a-writing-call-takes-a-nested-operand-that-returns-a-copy-of-the-local -->
The writing call's own later operand takes a copy of the local's text. The copy is read before the write, so it counts the old 8 bytes while the local holds the new text.

```maxon
typealias Tally = int(0 to u64.max)

function putK(mutates text String, k Tally) returns Tally
	text = "new"
	return k
end 'putK'

function rd(text String) returns Tally
	return text.byteLength() as Tally
end 'rd'

function id(text String) returns String
	return text.clone()
end 'id'

function main() returns ExitCode
	var label = "original"
	let k = putK(label, k: rd(id(label)))
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
8 new
```
```exitcode
0
```

<!-- test: await-of-an-async-then-a-read -->
An `async` started and awaited inside one operand writes the local before the next operand of the same statement reads it, so the read counts the 3 bytes the coroutine wrote.

```maxon
typealias Tally = int(0 to u64.max)

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function slow(mutates text String) returns Tally
	sleep(1)
	text = "new"
	return 0
end 'slow'

function main() returns ExitCode
	var label = "original"
	let k = two2(await async slow(label), text: label)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
3 new
```
```exitcode
0
```

<!-- test: closure-capture-before -->
A closure literal capturing the local runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyFn = function() returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function call2(f TallyFn, k Tally) returns Tally
	return try f() + k otherwise panic("out of range")
end 'call2'

function main() returns ExitCode
	var label = "original"
	let k = call2(function() gives label.byteLength() as Tally, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-byref-order/closure-capture-before.maxon:20:69: use of moved value 'label': its ownership moved to the closure that captures it; copy what the closure reads of 'label' into a 'let' before it and capture that, or make the closure in a function that is lent 'label' by a parameter, which the closure borrows
```

<!-- test: closure-capture-after -->
A closure literal capturing the local runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyFn = function() returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function call3(k Tally, f TallyFn) returns Tally
	return try f() + k otherwise panic("out of range")
end 'call3'

function main() returns ExitCode
	var label = "original"
	let k = call3(put(label), f: function() gives label.byteLength() as Tally)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: two-parameters-two-locals -->
One call rewrites two locals and one of them is read after it.

```maxon
typealias Tally = int(0 to u64.max)

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put2(mutates a String, mutates b String) returns Tally
	a = "replaced"
	b = "replaced"
	return 1
end 'put2'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	var other = "other"
	let p = PB.build(put2(label, b: other), second: label)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: two-parameters-one-local -->
One call rewrites the same local through both parameters.

```maxon
typealias Tally = int(0 to u64.max)

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put2(mutates a String, mutates b String) returns Tally
	a = "replaced"
	b = "replaced"
	return 1
end 'put2'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let p = PB.build(put2(label, b: label), second: label)
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/two-parameters-one-local.maxon:24:34: 'label' and 'label' overlap, and 'label' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: by-reference-call-returns-the-old-value -->
The writing call returns the old value; the local read after it holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function putId(mutates text String) returns String
	let old = text.clone()
	text = "replaced"
	return old
end 'putId'

function keep(_ T) uses T
end 'keep'

function wrap(k Tally) returns Tally
	return k
end 'wrap'

function main() returns ExitCode
	var label = "original"
	let p = PA.build(putId(label), second: wrap(label.byteLength() as Tally))
	keep(p)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: push-after-the-write-twice -->
A push after the write, then another push of the local's length.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	var items = TallyArray.create(0)
	items.push(sum(put(label), b: label.byteLength() as Tally))
	items.push(label.byteLength() as Tally)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: error.an-assignment-target-handed-by-reference-in-its-own-value-is-refused -->
The right-hand side of an assignment hands the field that is the assignment's target to a call that writes it. The target changes while its value is still being computed.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	h.g = "x" if put(h.g) > 0 else "y"
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:28:21: 'h.g' is the target of an assignment whose value is still being computed, and this changes it; compute the value into a variable first
```

<!-- test: function-value-before -->
A function value of `put` writes through its by-reference parameter, and an earlier operand reads the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let step = put
	let k = two(label, k: step(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/function-value-before.maxon:19:29: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: function-value-after -->
The same indirect call, the local read after it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let step = put
	let k = two2(step(label), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: function-value-ternary-condition -->
A ternary condition reads the local before the call through a function value writes it. The condition reads the old text, 8 bytes, so the arm that writes runs.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let step = put
	let k = step(label) if label.byteLength() > 3 else 0
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: function-value-ternary-after -->
The indirect call is the condition and the arm reads after it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let step = put
	let k = label.byteLength() as Tally if step(label) > 0 else 0
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: function-value-later-operand -->
A later operand reads the local after the indirect call.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let step = put
	let k = sum(step(label), b: label.byteLength() as Tally)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: function-typed-parameter-before -->
A function-typed parameter called with a by-reference variable beside an earlier read.

```maxon
typealias Tally = int(0 to u64.max)

typealias PutFn = function(mutates String) returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function drive(step PutFn, mutates text String) returns Tally
	return two(text, k: step(text))
end 'drive'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = drive(put, text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/function-typed-parameter-before.maxon:12:27: 'text' is borrowed by the argument 'text', which the enclosing call holds while this runs; pass a copy: 'text.clone()', or compute this first into a variable
```

<!-- test: function-typed-parameter-after -->
The same call with the read after it.

```maxon
typealias Tally = int(0 to u64.max)

typealias PutFn = function(mutates String) returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function driveAfter(step PutFn, mutates text String) returns Tally
	return two2(step(text), text: text)
end 'driveAfter'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = driveAfter(put, text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: for-binding-field-cell-before -->
A field cell of a `for` binding is read beside the by-reference call.

```maxon
typealias Tally = int(0 to u64.max)

typealias HolderArray = Array with Holder

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var items = HolderArray.create(0)
	items.push(Holder.create())
	for mutates e in items 'each'
		keep(PA.build(e.f, second: put(e.f)))
	end 'each'
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/for-binding-field-cell-before.maxon:44:36: 'e.f' is borrowed by the argument 'e.f', which the enclosing call holds while this runs; pass a copy: 'e.f.clone()', or compute this first into a variable
```

<!-- test: for-binding-field-cell-after -->
The field of a `for` binding is handed by reference and read by a later operand. The read sees the text the call wrote.

```maxon
typealias Tally = int(0 to u64.max)

typealias HolderArray = Array with Holder

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'

	function mix(text String, k Tally) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix'

	function mix2(k Tally, text String) returns Tally
		return try (text.byteLength() as Tally) + k otherwise panic("out of range")
	end 'mix2'
end 'Holder'

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var items = HolderArray.create(0)
	items.push(Holder.create())
	for mutates e in items 'each'
		let p = PB.build(put(e.f), second: e.f)
		print("{p.first} {p.second}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
1 new
```
```exitcode
0
```

<!-- test: loop-body-alias-after-the-write -->
The write and the later read inside a loop body.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	var held = 0 as Tally
	var i = 0 as Tally
	while i < 1 'again'
		held = sum(put(label), b: label.byteLength() as Tally)
		i = i + 1
	end 'again'
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: let-alias-sibling-field-before -->
A copy of the record is taken before the call that writes the record's field. The copy is a value of its own, so it still holds the old string after the write: `p.first` is the string `h.f` held before the call.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(mutates h Holder) returns ExitCode
	let h2 = h.clone()
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	var holder = Holder.create()
	return run(holder)
end 'main'
```
```stdout
original replaced
```
```exitcode
0
```

<!-- test: let-alias-sibling-field-after -->
A `let` alias of a parameter is read after the write.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

type PB
	export var first as Tally
	export var second as String

	static function build(first Tally, second String) returns Self
		return Self{first: first, second: second.clone()}
	end 'build'
end 'PB'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(mutates h Holder) returns ExitCode
	let h2 = h.clone()
	let p = PB.build(put(h.f), second: h2.g)
	print("{p.second} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	var holder = Holder.create()
	return run(holder)
end 'main'
```
```stdout
other replaced
```
```exitcode
0
```

<!-- test: error.a-parameter-bound-to-a-var-and-a-let-is-refused -->
A parameter only lends its value, so binding it to a `var` and to a `let` is refused at each bind, before the loop that reassigns the first.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start
	let h2 = start
	var i = 0 as Tally
	while i < 2 'loop'
		let p = PA.build(h2.f, second: put(h.f))
		print("{p.first}\n")
		h = Holder.create()
		i = i + 1
	end 'loop'
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:10: 'start' is borrowed, not owned, so it cannot be moved into variable 'h'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:29:11: 'start' is borrowed, not owned, so it cannot be moved into variable 'h2'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: view-alias-source-reassigned-before-the-statement -->
`h2` names the record `h` held when the view was taken, and `h` was rebound to another record, so `put(h.f)` writes a record `h2.g` does not read.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let h2 = h
	h = Holder.create()
	let p = PA.build(h2.g, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'main'
```
```stdout
b replaced
```
```exitcode
0
```

<!-- test: view-alias-source-reassigned-on-one-path -->
On the path that skips the `if`, `h` still holds the record `h2` views, so the hold on `h2.f` keeps the old string alive across the write of `h.f`.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	let n = "x".count()
	if n > 5 'rebind'
		h = Holder.create()
	end 'rebind'
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced
```
```exitcode
0
```

<!-- test: error.let-alias-of-a-var-rebound-on-one-path-is-moved-after-the-branch -->
`let h2 = h` moves `h`, so rebinding `h` in only one branch leaves it moved on the path that skipped the branch.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let h2 = h
	let n = "x".count()
	if n > 5 'rebind'
		h = Holder.create()
	end 'rebind'
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-byref-order/error.let-alias-of-a-var-rebound-on-one-path-is-moved-after-the-branch.maxon:34:37: use of moved value 'h': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-let-assigned-to-a-var-is-moved-and-its-read-after-is-refused -->
A parameter cannot be bound to a `var` and a `let`, and assigning the `let` to the `var` moves it, so the read of the `let` after the assignment is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start
	let h2 = start
	h = h2
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:10: 'start' is borrowed, not owned, so it cannot be moved into variable 'h'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:29:11: 'start' is borrowed, not owned, so it cannot be moved into variable 'h2'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:31:19: use of moved value 'h2': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: let-alias-source-rebound-to-another-alias -->
The source of a `let` alias is rebound to a second alias of the same record.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	let h3 = start.clone()
	h = h3
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced
```
```exitcode
0
```

<!-- test: error.a-let-in-a-conditional-assigned-to-a-var-is-moved-and-its-read-after-is-refused -->
A parameter cannot be bound to a `var` and a `let`, and assigning a conditional whose taken arm is the `let` to the `var` moves the `let`, so its read after the assignment is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start
	let h2 = start
	let n = "x".count()
	h = h2 if n < 5 else Holder.create()
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:10: 'start' is borrowed, not owned, so it cannot be moved into variable 'h'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:29:11: 'start' is borrowed, not owned, so it cannot be moved into variable 'h2'; use 'start.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:32:19: use of moved value 'h2': its ownership moved to the result of a conditional or match
```

<!-- test: let-alias-source-rebound-to-a-call-that-returns-the-alias -->
The source of a `let` alias is rebound to a call result that returns the alias.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function same(holder Holder) returns Holder
	return holder.clone()
end 'same'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	h = same(h2)
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced
```
```exitcode
0
```

<!-- test: let-alias-source-rebound-through-a-call-on-the-source -->
The source of a `let` alias of a parameter is rebound to a call result that returns the very record `h` held, so `h` still names the record `h2` names.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function same(holder Holder) returns Holder
	return holder.clone()
end 'same'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	h = same(h)
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced
```
```exitcode
0
```

<!-- test: let-alias-source-rebound-to-a-conditional-of-the-source -->
The source of a `let` alias of a parameter is rebound to a conditional whose taken arm is the record `h` held, so `h` still names the record `h2` names.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	let n = "x".count()
	h = h if n < 5 else Holder.create()
	let p = PA.build(h2.f, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced
```
```exitcode
0
```

<!-- test: view-alias-source-reassigned-on-both-paths -->
After the `if`, `h` holds one of two records both made after the view, so `h2` names neither and `put(h.f)` writes a record `h2.g` does not read.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let h2 = h
	h = Holder.create()
	let n = "x".count()
	if n > 5 'again'
		h = Holder.create()
	end 'again'
	let p = PA.build(h2.g, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'main'
```
```stdout
b replaced
```
```exitcode
0
```

<!-- test: let-alias-source-moved-into-a-var-then-rebound -->
A `var` that took the record by move is the cell `o.f`, and `h` is rebound to another record. A copy made before the call is read by an earlier argument of the writing call: it keeps the old string while `o.f` is written and `h` keeps its own record.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start.clone()
	let h2 = start.clone()
	var o = h
	h = Holder.create()
	let p = PA.build(h2.f, second: put(o.f))
	print("{p.first} {o.f} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced a
```
```exitcode
0
```

<!-- test: let-alias-moved-var-aliased-again -->
A second `let` alias of the parameter reads the record before the write of `o.f`, which took the record by move.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Holder) returns ExitCode
	var h = start.clone()
	var o = h
	let h3 = start.clone()
	h = Holder.create()
	let p = PA.build(h3.f, second: put(o.f))
	print("{p.first} {o.f} {h.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Holder.create())
end 'main'
```
```stdout
a replaced a
```
```exitcode
0
```

<!-- test: let-alias-source-moved-to-a-var-and-rebound-nested-path -->
The cell is a nested field path of the `var` that took the record by move, and `w2.inner.f` is read before the write of `o.inner.f`.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type Wrapper
	export var inner as Holder

	static function create() returns Self
		return Self{inner: Holder.create()}
	end 'create'
end 'Wrapper'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function run(start Wrapper) returns ExitCode
	var w = start.clone()
	let w2 = start.clone()
	var o = w
	w = Wrapper.create()
	let p = PA.build(w2.inner.f, second: put(o.inner.f))
	print("{p.first} {o.inner.f} {w.inner.f}\n")
	return 0
end 'run'

function main() returns ExitCode
	return run(Wrapper.create())
end 'main'
```
```stdout
a replaced a
```
```exitcode
0
```

<!-- test: view-alias-source-rebound-to-a-factory-that-returns-a-local -->
The factory builds a local record and returns it, so `h` names a record `h2` does not, and `put(h.f)` writes a record `h2.g` does not read.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		var built = Self{f: "x", g: "y"}
		built.f = "a"
		built.g = "b"
		return built
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let h2 = h
	h = Holder.create()
	let p = PA.build(h2.g, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'main'
```
```stdout
b replaced
```
```exitcode
0
```

<!-- test: view-alias-source-rebound-to-an-older-var -->
`h` takes the record of a `var` made before the view, which is not the record `h2` views, so `put(h.f)` writes a record `h2.g` does not read.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let older = Holder.create()
	let h2 = h
	h = older
	let p = PA.build(h2.g, second: put(h.f))
	print("{p.first} {h.f}\n")
	return 0
end 'main'
```
```stdout
b replaced
```
```exitcode
0
```

<!-- test: view-alias-source-rebound-to-fresh-records-in-a-loop -->
`h` holds a fresh record at the loop head and after every lap, none of which `h2` views, so `put(h.f)` writes a record `h2.g` does not read.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "a", g: "b"}
	end 'create'
end 'Holder'

type PA
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'PA'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let h2 = h
	h = Holder.create()
	var i = 0 as Tally
	while i < 2 'loop'
		let p = PA.build(h2.g, second: put(h.f))
		print("{p.first} {h.f}\n")
		h = Holder.create()
		i = i + 1
	end 'loop'
	return 0
end 'main'
```
```stdout
b replaced
b replaced
```
```exitcode
0
```

<!-- test: closure-parameter-is-the-root-before -->
The by-reference cell is a closure's own parameter, read by an earlier operand of the same call inside the closure body.

```maxon
typealias Tally = int(0 to u64.max)

typealias StepFn = function(mutates String) returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function apply(step StepFn, mutates text String) returns Tally
	return step(text)
end 'apply'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = apply(function(mutates s String) gives two(s, k: put(s)), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/closure-parameter-is-the-root-before.maxon:24:63: 's' is borrowed by the argument 's', which the enclosing call holds while this runs; pass a copy: 's.clone()', or compute this first into a variable
```

<!-- test: closure-parameter-is-the-root-with-an-earlier-name -->
A name the file spelled earlier is not an operand of the closure body's own statement.

```maxon
typealias Tally = int(0 to u64.max)

typealias StepFn = function(mutates String) returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function measure(s String) returns Tally
	return s.byteLength() as Tally
end 'measure'

function apply(step StepFn, mutates text String) returns Tally
	return step(text)
end 'apply'

function main() returns ExitCode
	var label = "original"
	let k = apply(function(mutates s String) gives put(s), text: label)
	print("{k} {label} {measure(label)}\n")
	return 0
end 'main'
```
```stdout
1 replaced 8
```
```exitcode
0
```

<!-- test: keyword-named-root-before -->
The by-reference cell is a parameter named by a keyword, read by an earlier operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function drive(mutates type String) returns Tally
	return two(type, k: put(type))
end 'drive'

function keep(_ T) uses T
end 'keep'

function main() returns ExitCode
	var label = "original"
	let k = drive(label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/keyword-named-root-before.maxon:14:26: 'type' is borrowed by the argument 'type', which the enclosing call holds while this runs; pass a copy: 'type.clone()', or compute this first into a variable
```

<!-- test: map-literal-key-reads-the-root -->
A map literal's key is an operand that reads the local before the call rewrites it: the map holds the key 0, and the local holds 1 after the statement.

```maxon
typealias Tally = int(0 to u64.max)

typealias CountMap = Map with (Tally, Tally)

function bump(mutates n Tally) returns Tally
	n = try n + 1 otherwise panic("out of range")
	return n
end 'bump'

function tally(m CountMap, k Tally) returns Tally
	let seen = try m.get(0 as Tally) otherwise 99
	return try seen + k otherwise panic("out of range")
end 'tally'

function main() returns ExitCode
	var n = 0 as Tally
	let k = tally([n: 1 as Tally], k: bump(n))
	print("{k} {n}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: for-binder-named-like-the-root -->
A loop variable spelled like the local is a different binding, so the header's one read of the local is the cell.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function bump(mutates n Tally) returns Tally
	n = try n + 1 otherwise panic("out of range")
	return n
end 'bump'

function spread(k Tally) returns TallyArray
	return [k, k]
end 'spread'

function main() returns ExitCode
	var x = 0 as Tally
	var total = 0 as Tally
	for x in spread(bump(x)) 'each'
		total = try total + x otherwise panic("out of range")
	end 'each'
	print("{total}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: match-payload-named-like-the-root -->
A payload bound by an earlier arm is a different binding from the local a later arm passes by reference.

```maxon
typealias Tally = int(0 to u64.max)

union Slot
	some(value Tally)
	none
end 'Slot'

function bump(mutates n Tally) returns Tally
	n = try n + 1 otherwise panic("out of range")
	return n
end 'bump'

function main() returns ExitCode
	var label = 0 as Tally
	let slot = Slot.some(5)
	let r = match slot 'm'
		some(label) gives label
		none gives bump(label)
	end 'm'
	print("{r}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: closure-with-commas-in-brackets -->
A closure whose own parameter is spelled like the local, with commas inside a bracketed body, reads nothing of the local.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias SpreadFn = function(Tally) returns TallyArray

function bump(mutates n Tally) returns Tally
	n = try n + 1 otherwise panic("out of range")
	return n
end 'bump'

function drive(spread SpreadFn, k Tally) returns Tally
	return try k + (spread(k).count() as Tally) otherwise panic("out of range")
end 'drive'

function main() returns ExitCode
	var x = 0 as Tally
	let r = drive(function(x Tally) gives [x, x], k: bump(x))
	print("{r}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: self-field-cell-before -->
A bare writable field of `self` is handed by reference and read by an earlier operand. The root is `self`, so the read runs before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Holder
	export var label as String

	static function create() returns Self
		return Self{label: "original"}
	end 'create'

	function run(mutates self) returns Tally
		return two(label, k: put(label))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/self-field-cell-before.maxon:24:28: 'self.label' is borrowed by the argument 'self.label', which the enclosing call holds while this runs; pass a copy: 'self.label.clone()', or compute this first into a variable
```

<!-- test: self-field-cell-after -->
A bare writable field of `self` is handed by reference and read by a later operand. The read runs after the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

type Holder
	export var label as String

	static function create() returns Self
		return Self{label: "original"}
	end 'create'

	function run(mutates self) returns Tally
		return two2(put(label), text: label)
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: self-field-explicit-cell-before -->
The field of `self` spelled `self.label` is the same root as the bare name.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Holder
	export var label as String

	static function create() returns Self
		return Self{label: "original"}
	end 'create'

	function run(mutates self) returns Tally
		return two(self.label, k: put(self.label))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/self-field-explicit-cell-before.maxon:24:38: 'self.label' is borrowed by the argument 'self.label', which the enclosing call holds while this runs; pass a copy: 'self.label.clone()', or compute this first into a variable
```

<!-- test: self-field-bare-then-explicit-cell-before -->
The bare name and `self.label` name one root, so a read spelled one way refuses a cell spelled the other.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Holder
	export var label as String

	static function create() returns Self
		return Self{label: "original"}
	end 'create'

	function run(mutates self) returns Tally
		return two(self.label, k: put(label))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/self-field-bare-then-explicit-cell-before.maxon:24:33: 'self.label' is borrowed by the argument 'self.label', which the enclosing call holds while this runs; pass a copy: 'self.label.clone()', or compute this first into a variable
```

<!-- test: self-field-path-cell-before -->
A field of a record held in a field of `self` is handed by reference and read by an earlier operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Inner
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Inner'

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function run(mutates self) returns Tally
		return two(inner.f, k: put(inner.f))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/self-field-path-cell-before.maxon:32:36: 'self.inner.f' is borrowed by the argument 'self.inner.f', which the enclosing call holds while this runs; pass a copy: 'self.inner.f.clone()', or compute this first into a variable
```

<!-- test: self-field-explicit-path-cell-before -->
The same field path spelled through `self`.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Inner
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Inner'

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function run(mutates self) returns Tally
		return two(self.inner.f, k: put(self.inner.f))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	keep(h.run())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/self-field-explicit-path-cell-before.maxon:32:46: 'self.inner.f' is borrowed by the argument 'self.inner.f', which the enclosing call holds while this runs; pass a copy: 'self.inner.f.clone()', or compute this first into a variable
```

<!-- test: self-field-sibling-field-before -->
Another field of `self` is read by an earlier operand while a later operand hands a field of `self` by reference. The other field is a place of its own: it keeps its text while the field is written.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Holder
	export var label as String
	export var other as String

	static function create() returns Self
		return Self{label: "original", other: "other"}
	end 'create'

	function run(mutates self) returns Tally
		return two(other, k: put(label))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	let k = h.run()
	print("{k} {h.label} {h.other}\n")
	return 0
end 'main'
```
```stdout
6 new other
```
```exitcode
0
```

<!-- test: self-field-method-receiver-before -->
A method called on a field of `self` reads the old text, 8 bytes, before a later operand hands the same field by reference and writes it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

type Holder
	export var label as String

	static function create() returns Self
		return Self{label: "original"}
	end 'create'

	function run(mutates self) returns Tally
		return sum(label.byteLength() as Tally, b: put(label))
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	let k = h.run()
	print("{k} {h.label}\n")
	return 0
end 'main'
```
```stdout
9 new
```
```exitcode
0
```

<!-- test: local-var-cell-before -->
A local `var` is handed by reference and read by an earlier operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var label = "original"
	let k = two(label, k: put(label))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/local-var-cell-before.maxon:18:28: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: local-var-cell-after -->
A local `var` is handed by reference and read by a later operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var label = "original"
	let k = two2(put(label), text: label)
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: local-var-field-path-cell-before -->
A field of a record held in a local `var` is handed by reference and read by an earlier operand.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let k = two(holder.f, k: put(holder.f))
	keep(k)
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/local-var-field-path-cell-before.maxon:26:38: 'holder.f' is borrowed by the argument 'holder.f', which the enclosing call holds while this runs; pass a copy: 'holder.f.clone()', or compute this first into a variable
```

<!-- test: local-var-method-receiver-before -->
A method called on a local `var` is read before a later operand of the same call writes the local: the sum counts the old text, 8 bytes and the call's 1, and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let k = sum(label.byteLength() as Tally, b: put(label))
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
9 new
```
```exitcode
0
```

<!-- test: function-value-two-cells-one-local -->
One local handed to two `mutates` positions of a call through a function value overlaps itself: the call is refused, whatever the function the value names does.

```maxon
function swapTexts(mutates a String, mutates b String)
	a = "left"
	b = "right"
end 'swapTexts'

function main() returns ExitCode
	var s = "start"
	let f = swapTexts
	f(s, s)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/function-value-two-cells-one-local.maxon:10:7: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: witness-dispatch-two-cells-one-local -->
One local handed to two `mutates` positions of an interface requirement overlaps itself: the call is refused, whatever the conformer does.

```maxon
interface Swapper
	function swap(mutates a String, mutates b String)
end 'Swapper'

type Plain implements Swapper
	export var tag = "plain"

	static function create() returns Self
		return Self{}
	end 'create'

	function swap(mutates a String, mutates b String)
		a = "left"
		b = "right"
	end 'swap'
end 'Plain'

function drive(w Swapper)
	var s = "start"
	w.swap(s, b: s)
	print("{s}\n")
end 'drive'

function main() returns ExitCode
	let p = Plain.create()
	drive(p)
	print("{p.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/witness-dispatch-two-cells-one-local.maxon:21:15: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: leading-sibling-method-call-before -->
A later argument that leads with the local but is not the whole local is read before the call writes the local: it reads the old 8 bytes while the local holds the new text.

```maxon
typealias Tally = int(0 to u64.max)

function fill(mutates text String, n Tally) returns Tally
	text = "new"
	return n
end 'fill'

function main() returns ExitCode
	var label = "original"
	let k = fill(label, n: label.byteLength() as Tally)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
8 new
```
```exitcode
0
```

<!-- test: call-receiver-write-then-argument-read -->
A call that is the receiver of a method call runs before that method call's arguments: the receiver writes the local, and the argument reads the 3 bytes it wrote.

```maxon
typealias Tally = int(0 to u64.max)

type Meter
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function add(text String) returns Tally
		return try self.n + (text.byteLength() as Tally) otherwise panic("out of range")
	end 'add'
end 'Meter'

function putMeter(mutates text String) returns Meter
	text = "new"
	return Meter.create()
end 'putMeter'

function main() returns ExitCode
	var label = "original"
	let k = putMeter(label).add(label)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
6 new
```
```exitcode
0
```

<!-- test: call-receiver-write-then-other-argument -->
The same receiver call beside an argument that does not read the written local.

```maxon
typealias Tally = int(0 to u64.max)

type Meter
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function add(text String) returns Tally
		return try self.n + (text.byteLength() as Tally) otherwise panic("out of range")
	end 'add'
end 'Meter'

function putMeter(mutates text String) returns Meter
	text = "replaced"
	return Meter.create()
end 'putMeter'

function main() returns ExitCode
	var label = "original"
	let other = "abc"
	let k = putMeter(label).add(other)
	print("{k} {label}\n")
	return 0
end 'main'
```
```stdout
6 replaced
```
```exitcode
0
```

<!-- test: else-if-try-after-the-first-condition -->
A catching `else if` condition begins after the first condition has finished, so it does not overlap the first condition's reads.

```maxon
enum Fault implements Error
	broken
end 'Fault'

function probe(text String) throws Fault
	if text.byteLength() > 3 'long'
		throw Fault.broken
	end 'long'
end 'probe'

function fill(mutates text String) throws Fault
	if text.isEmpty() 'empty'
		throw Fault.broken
	end 'empty'
	text = "replaced"
end 'fill'

function main() returns ExitCode
	var s = "original"
	if try probe(s) 'first'
		print("first\n")
	end 'first' else if try fill(s) 'second'
		print("second {s}\n")
	end 'second'
	return 0
end 'main'
```
```stdout
second replaced
```
```exitcode
0
```

<!-- test: else-if-try-after-a-plain-condition -->
A plain condition's reads are finished before a catching `else if` begins.

```maxon
enum Fault implements Error
	broken
end 'Fault'

function fill(mutates text String) throws Fault
	if text.isEmpty() 'empty'
		throw Fault.broken
	end 'empty'
	text = "replaced"
end 'fill'

function main() returns ExitCode
	var s = "original"
	if s.byteLength() < 3 'short'
		print("short\n")
	end 'short' else if try fill(s) 'second'
		print("second {s}\n")
	end 'second'
	return 0
end 'main'
```
```stdout
second replaced
```
```exitcode
0
```

<!-- test: panic-handler-reads-in-its-own-frame -->
A `panic` handler diverges, so the read of the local in its message does not precede a later operand's write.

```maxon
typealias Tally = int(0 to u64.max)

enum Fault implements Error
	broken
end 'Fault'

function g(n Tally) returns Tally throws Fault
	if n > 5 'big'
		throw Fault.broken
	end 'big'
	return n
end 'g'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function combine(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'combine'

function main() returns ExitCode
	var x = "original"
	let k = combine(try g(2) otherwise panic("bad {x}"), b: put(x))
	print("{k} {x}\n")
	return 0
end 'main'
```
```stdout
3 replaced
```
```exitcode
0
```

<!-- test: witness-candidates-disagree-on-a-cell -->
A position that any requirement of the called name takes by reference is lent, though the arity that picks the requirement is known only after the arguments.

```maxon
interface Base
	function swap(a String, b String, c String)
end 'Base'

interface Sub extends Base
	function swap(mutates a String, mutates b String)
end 'Sub'

function drive(w Sub)
	var s = "start"
	w.swap(s, b: s)
	print("{s}\n")
end 'drive'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/witness-candidates-disagree-on-a-cell.maxon:12:15: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: self-field-receiver-beside-a-field-cell -->
A method called on one field of `self` takes another field of `self` by reference. The receiver field and the cell are places of their own: the method reads its own 3 and the cell field holds 4 plus 3.

```maxon
typealias Tally = int(0 to u64.max)

type Gauge
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function bump(mutates by Tally)
		by = try by + self.n otherwise panic("out of range")
	end 'bump'
end 'Gauge'

type Holder
	export var gauge as Gauge
	export var level as Tally

	static function create() returns Self
		return Self{gauge: Gauge.create(), level: 4}
	end 'create'

	function run(mutates self)
		gauge.bump(level)
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.run()
	print("{h.level}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: self-field-receiver-parameter-beside-a-field-cell -->
The same call through a receiver that is a parameter reads nothing of `self` before the write.

```maxon
typealias Tally = int(0 to u64.max)

type Gauge
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function bump(mutates by Tally)
		by = try by + self.n otherwise panic("out of range")
	end 'bump'
end 'Gauge'

type Holder
	export var level as Tally

	static function create() returns Self
		return Self{level: 4}
	end 'create'

	function run(mutates self, gauge Gauge)
		gauge.bump(level)
	end 'run'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.run(Gauge.create())
	print("{h.level}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: record-method-result-beside-a-field-cell-before -->
A later argument that is a method call on the record whose field the call hands by reference reads the record before the write: the result holds the old 5 while the field holds 6.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'

	function copy() returns Holder
		return Holder.create(self.n)
	end 'copy'
end 'Holder'

function bump(mutates n Coord, h Holder) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return h.n
end 'bump'

function main() returns ExitCode
	var h = Holder.create(5)
	let seen = bump(h.n, h: h.copy())
	print("{seen} {h.n}\n")
	return 0
end 'main'
```
```stdout
5 6
```
```exitcode
0
```

<!-- test: error.a-closure-handing-a-captured-field-by-reference-beside-a-read-of-it-is-refused -->
A closure typed `mutates captures` hands a field of a record it captured to a call that writes it, and an earlier argument of the same call reads the field. The read is a plain argument that the enclosing call still borrows when the field is written.

```maxon
typealias Tally = int(0 to u64.max)

typealias Probe = function() returns Tally mutates captures

type Box
	export var s as String

	static function create() returns Self
		return Self{s: "original"}
	end 'create'
end 'Box'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function keep(_ T) uses T
end 'keep'

function two(text String, k Tally) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two'

function main() returns ExitCode
	var c = Box.create()
	var f = (function() gives two(c.s, k: put(c.s))) as Probe
	keep(f())
	print("ok\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:28:46: 'c.s' is borrowed by the argument 'c.s', which the enclosing call holds while this runs; pass a copy: 'c.s.clone()', or compute this first into a variable
```

<!-- test: captured-record-field-cell-after -->
A closure that writes the field of a record it captured is typed `mutates captures`. A later operand of its body reads the field after the call wrote it, and the closure reads the 3 bytes the call wrote.

```maxon
typealias Tally = int(0 to u64.max)

typealias Probe = function() returns Tally mutates captures

type Box
	export var s as String

	static function create() returns Self
		return Self{s: "original"}
	end 'create'
end 'Box'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function two2(k Tally, text String) returns Tally
	return try (text.byteLength() as Tally) + k otherwise panic("out of range")
end 'two2'

function main() returns ExitCode
	var c = Box.create()
	var f = (function() gives two2(put(c.s), text: c.s)) as Probe
	let k = f()
	print("{k}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: same-call-sibling-of-a-string-cell-the-callee-appends-to -->
A `mutates` String parameter that the callee only appends to still takes the local by reference, so a plain argument of the same call that names the same local overlaps it.

```maxon
function fillStr(mutates a String, b String)
	a = "{a}x"
	a = "{a}{b}"
end 'fillStr'

function main() returns ExitCode
	var s = "ab"
	fillStr(s, b: s)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/same-call-sibling-of-a-string-cell-the-callee-appends-to.maxon:9:16: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: same-call-sibling-of-a-record-parameter-the-callee-only-writes -->
A `mutates` array parameter that the callee pushes to, beside a copy of the same local, is legal: nothing overwrites what the copy read.

```maxon
typealias StringArray = Array with String

function fill(mutates a StringArray, b StringArray)
	a.push("x {b.count()}")
end 'fill'

function main() returns ExitCode
	var x = StringArray.create(0)
	fill(x, b: x.clone())
	print("{x.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: two-cells-of-one-local-the-callee-appends-to -->
Two `mutates` String positions of one call that name the same local overlap whether or not the callee reassigns either.

```maxon
function both(mutates a String, mutates b String)
	a = "{a}a"
	b = "{b}b"
end 'both'

function main() returns ExitCode
	var s = "ab"
	both(s, b: s)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/two-cells-of-one-local-the-callee-appends-to.maxon:9:13: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: a-sibling-field-read-beside-a-field-cell-is-a-place-of-its-own -->
A sibling field of the cell's record is read as a plain argument beside the cell: it is a place of its own, so the call reads its 5 bytes and the cell's new 6.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord
	export var a as String

	static function create() returns Self
		return Self{n: 5, a: "label"}
	end 'create'
end 'Holder'

function bump(mutates n Coord, text String) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return try (text.byteLength() as Coord) + n otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var h = Holder.create()
	let k = bump(h.n, text: h.a)
	print("{k}\n")
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: cure-names-the-other-operand-a-receiver -->
A receiver that reads the record whose field the method takes by reference is the other operand, and the cure names it.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'

	function settle(mutates m Coord) returns Coord
		m = try m + 1 otherwise panic("out of range")
		return self.n
	end 'settle'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(5)
	print("{h.settle(h.n)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/cure-names-the-other-operand-a-receiver.maxon:19:21: 'h' and 'h.n' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: cure-rewrite-of-a-receiver-compiles -->
The rewrite the cure names compiles: the copy is another record, so the receiver no longer reads the cell's local.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'

	function settle(mutates m Coord) returns Coord
		m = try m + 1 otherwise panic("out of range")
		return self.n
	end 'settle'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(5)
	let copy = h.clone()
	print("{copy.settle(h.n)} {h.n}\n")
	return 0
end 'main'
```
```stdout
5 6
```
```exitcode
0
```

<!-- test: cure-rewrite-of-a-sibling-field-compiles -->
The rewrite the cure names compiles: the sibling is read into a `let` in an earlier statement.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord
	export var a as String

	static function create() returns Self
		return Self{n: 5, a: "label"}
	end 'create'
end 'Holder'

function bump(mutates n Coord, text String) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return try (text.byteLength() as Coord) + n otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var h = Holder.create()
	let copy = h.a.clone()
	let k = bump(h.n, text: copy)
	print("{k}\n")
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: throw-handler-reads-in-its-own-frame -->
A `throw` handler diverges, so the read of the local in the thrown value does not precede a later operand's write.

```maxon
typealias Tally = int(0 to u64.max)

union Fault implements Error
	sized(n Tally)
end 'Fault'

function g(n Tally) returns Tally throws Fault
	if n > 5 'big'
		throw Fault.sized(n)
	end 'big'
	return n
end 'g'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function combine(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'combine'

function run() returns Tally throws Fault
	var x = "original"
	return combine(try g(2) otherwise throw Fault.sized(x.byteLength() as Tally), b: put(x))
end 'run'

function main() returns ExitCode
	let k = try run() otherwise 0
	print("{k}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: two-fields-of-one-record-handed-by-reference-are-two-places -->
Two `mutates` positions that name different fields of one record are two cells of two places: the call swaps them.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var a as Coord
	export var b as Coord

	static function create() returns Self
		return Self{a: 1, b: 2}
	end 'create'
end 'Holder'

function swap(mutates x Coord, mutates y Coord)
	let t = x
	x = y
	y = t
end 'swap'

function main() returns ExitCode
	var h = Holder.create()
	swap(h.a, y: h.b)
	print("{h.a} {h.b}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: cure-rewrite-of-two-cells-of-one-root-compiles -->
The rewrite the cell cure names compiles: one field travels through a `var` copy that is stored back after the call.

```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var a as Coord
	export var b as Coord

	static function create() returns Self
		return Self{a: 1, b: 2}
	end 'create'
end 'Holder'

function swap(mutates x Coord, mutates y Coord)
	let t = x
	x = y
	y = t
end 'swap'

function main() returns ExitCode
	var h = Holder.create()
	var a = h.a
	swap(a, y: h.b)
	h.a = a
	print("{h.a} {h.b}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: view-of-a-cell-occupant-sent-after-a-store-and-a-hand-over -->
A `view` of a cell-resident `var` keeps the record it read after the `var` is rebound and the cell is handed by reference, and the service takes that record from the view.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, text String) returns Tally
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return text.byteLength() as Tally
	end 'keep'
end 'Store'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function fresh(n Tally) returns String
	return "{n} original"
end 'fresh'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = fresh(1)
	let v = a
	a = fresh(22)
	let k = put(a)
	let n = try await sink.keep(v) otherwise 0
	print("{k} {n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
1 10 replaced
```
```exitcode
0
```

<!-- test: let-of-a-cell-occupant-sent-after-a-store-and-a-hand-over -->
A `let` of a cell-resident `var` owns the record it read after the `var` is rebound and the cell is handed by reference, and the service takes that record from the `let`.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, text String) returns Tally
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return text.byteLength() as Tally
	end 'keep'
end 'Store'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function fresh(n Tally) returns String
	return "{n} original"
end 'fresh'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = fresh(1)
	let w = a
	a = fresh(22)
	let k = put(a)
	let n = try await sink.keep(w) otherwise 0
	print("{k} {n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
1 10 replaced
```
```exitcode
0
```

<!-- test: closure-capture-of-a-cell-lent-in-the-same-call-is-refused -->
A closure that captures a `var` moves it in, and the same call has already lent the `var`'s cell by reference.

```maxon
typealias Tally = int(0 to u64.max)

typealias Probe = function() returns Tally

function put2(mutates text String, f Probe) returns Tally
	text = "replaced"
	return f()
end 'put2'

function fresh(n Tally) returns String
	return "{n} original"
end 'fresh'

function main() returns ExitCode
	var a = fresh(1)
	let k = put2(a, f: function() gives a.byteLength() as Tally)
	print("{k} {a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-byref-order/closure-capture-of-a-cell-lent-in-the-same-call-is-refused.maxon:17:15: use of moved value 'a': its ownership moved to the closure that captures it; copy what the closure reads of 'a' into a 'let' before it and capture that, or make the closure in a function that is lent 'a' by a parameter, which the closure borrows
```

<!-- test: cure-rewrite-of-two-cells-of-one-string-compiles -->
The rewrite the cell cure names compiles for a `String` local: the copy is a `.clone()` in a `var`, stored back after the call.

```maxon
function both(mutates a String, mutates b String)
	a = "{a}a"
	b = "{b}b"
end 'both'

function main() returns ExitCode
	var s = "ab"
	var c = s.clone()
	both(c, b: s)
	s = c
	print("{s}\n")
	return 0
end 'main'
```
```stdout
aba
```
```exitcode
0
```

<!-- test: write-based-callee-never-writes-its-cell -->
The callee never writes its `mutates` parameter, and the plain argument that names the same local is a copy of it: the call reads both.

```maxon
typealias Tally = int(0 to u64.max)

function look(mutates a String, b String) returns Tally
	return (a.byteLength() as Tally) + (b.byteLength() as Tally)
end 'look'

function main() returns ExitCode
	var s = "abc"
	print("{look(s, b: s.clone())}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: write-based-callee-assigns-its-cell -->
The same call is refused once `look` assigns the parameter.

```maxon
typealias Tally = int(0 to u64.max)

function look(mutates a String, b String) returns Tally
	a = "replaced"
	return b.byteLength() as Tally
end 'look'

function main() returns ExitCode
	var s = "abc"
	print("{look(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-callee-assigns-its-cell.maxon:11:21: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-forwarded-to-a-writer -->
A `mutates` parameter that is only forwarded writes through the parameter it is forwarded to, so a plain argument that names the same local overlaps it.

```maxon
typealias Tally = int(0 to u64.max)

function inner(mutates x String)
	x = "replaced"
end 'inner'

function outer(mutates a String, b String) returns Tally
	inner(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-forwarded-to-a-writer.maxon:15:22: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-forwarded-to-a-reader -->
A `mutates` parameter forwarded to another that is never written writes nothing: the plain argument is a copy of the local, and both are read.

```maxon
typealias Tally = int(0 to u64.max)

function inner(mutates x String) returns Tally
	return x.byteLength() as Tally
end 'inner'

function outer(mutates a String, b String) returns Tally
	return try inner(a) + (b.byteLength() as Tally) otherwise panic("out of range")
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, b: s.clone())}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: write-based-forwarded-two-hops-to-a-writer -->
The written fact travels through every forwarding hop.

```maxon
typealias Tally = int(0 to u64.max)

function innermost(mutates x String)
	x = "replaced"
end 'innermost'

function middle(mutates m String)
	innermost(m)
end 'middle'

function outer(mutates a String, b String) returns Tally
	middle(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-forwarded-two-hops-to-a-writer.maxon:19:22: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-mutual-recursion-neither-writes-ping-first -->
Two functions that forward a `mutates` parameter to each other and never write it take a copy of the local beside it, whichever is declared first.

```maxon
typealias Tally = int(0 to u64.max)

function ping(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return pong(a, b: b, again: false)
	end 'forward'
	return b.byteLength() as Tally
end 'ping'

function pong(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return ping(a, b: b, again: false)
	end 'forward'
	return (a.byteLength() as Tally) + (b.byteLength() as Tally)
end 'pong'

function main() returns ExitCode
	var s = "abc"
	print("{ping(s, b: s.clone(), again: true)}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: write-based-mutual-recursion-neither-writes-pong-first -->
The same pair declared in the other order.

```maxon
typealias Tally = int(0 to u64.max)

function pong(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return ping(a, b: b, again: false)
	end 'forward'
	return (a.byteLength() as Tally) + (b.byteLength() as Tally)
end 'pong'

function ping(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return pong(a, b: b, again: false)
	end 'forward'
	return b.byteLength() as Tally
end 'ping'

function main() returns ExitCode
	var s = "abc"
	print("{ping(s, b: s.clone(), again: true)}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: write-based-mutual-recursion-one-writes-ping-first -->
One member of the cycle writes the parameter, so the other writes it through the forward.

```maxon
typealias Tally = int(0 to u64.max)

function ping(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return pong(a, b: b, again: false)
	end 'forward'
	return b.byteLength() as Tally
end 'ping'

function pong(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return ping(a, b: b, again: false)
	end 'forward'
	a = "replaced"
	return b.byteLength() as Tally
end 'pong'

function main() returns ExitCode
	var s = "abc"
	print("{ping(s, b: s, again: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-mutual-recursion-one-writes-ping-first.maxon:21:21: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-mutual-recursion-one-writes-pong-first -->
The same cycle declared in the other order.

```maxon
typealias Tally = int(0 to u64.max)

function pong(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return ping(a, b: b, again: false)
	end 'forward'
	a = "replaced"
	return b.byteLength() as Tally
end 'pong'

function ping(mutates a String, b String, again bool) returns Tally
	if again 'forward'
		return pong(a, b: b, again: false)
	end 'forward'
	return b.byteLength() as Tally
end 'ping'

function main() returns ExitCode
	var s = "abc"
	print("{ping(s, b: s, again: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-mutual-recursion-one-writes-pong-first.maxon:21:21: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-function-value-counts-every-position -->
A call through a function value knows no body, so a plain argument that names the local passed to a `mutates` position overlaps it, even when the function the value names never writes.

```maxon
typealias Tally = int(0 to u64.max)

function look(mutates a String, b String) returns Tally
	return (a.byteLength() as Tally) + (b.byteLength() as Tally)
end 'look'

function main() returns ExitCode
	var s = "abc"
	let f = look
	print("{f(s, s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-function-value-counts-every-position.maxon:11:15: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-interface-requirement-counts-every-position -->
A call through an interface requirement refuses a plain argument that names the local passed to a `mutates` position, even when every conformer only reads it.

```maxon
typealias Tally = int(0 to u64.max)

interface Looker
	function look(mutates a String, b String) returns Tally
end 'Looker'

type Plain implements Looker
	export var tag = "plain"

	static function create() returns Self
		return Self{}
	end 'create'

	function look(mutates a String, b String) returns Tally
		return (a.byteLength() as Tally) + (b.byteLength() as Tally)
	end 'look'
end 'Plain'

function drive(w Looker)
	var s = "start"
	print("{w.look(s, b: s)}\n")
end 'drive'

function main() returns ExitCode
	let p = Plain.create()
	drive(p)
	print("{p.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-interface-requirement-counts-every-position.maxon:22:23: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-callee-in-another-file -->
The written fact crosses files: the callee's file is parsed apart from the caller's.

```maxon
// --- file: lib/look.maxon
export function look(mutates a String, b String)
	print("{a.byteLength() + b.byteLength()}\n")
end 'look'

// --- file: app/main.maxon
function main() returns ExitCode
	var s = "abc"
	lib.look(s, b: s.clone())
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: write-based-callee-in-another-file-writes -->
The same call to the sibling that assigns the parameter.

```maxon
// --- file: lib/look.maxon
export function rewrite(mutates a String, b String)
	a = "replaced"
	print("{b}\n")
end 'rewrite'

// --- file: app/main.maxon
function main() returns ExitCode
	var s = "abc"
	lib.rewrite(s, b: s)
	return 0
end 'main'
```
```maxoncstderr
error E3186: app/specs/regions-byref-order/write-based-callee-in-another-file-writes.maxon:11:20: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: error.an-async-call-of-one-local-at-a-mutates-and-a-plain-parameter-is-refused -->
An `async` call hands one local to a `mutates` parameter and to a plain parameter. The two names overlap, and the callee would reach one place through both, whether or not it writes.

```maxon
typealias Tally = int(0 to u64.max)

function look(mutates a String, b String) returns Tally
	sleep(1)
	return try (a.byteLength() as Tally) + (b.byteLength() as Tally) otherwise panic("out of range")
end 'look'

function main() returns ExitCode
	var s = "abc"
	let promise = async look(s, b: s)
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:11:33: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-async-callee-writes -->
The coroutine that writes the parameter writes the caller's local.

```maxon
typealias Tally = int(0 to u64.max)

function look(mutates a String, b String) returns Tally
	sleep(1)
	a = "replaced"
	return b.byteLength() as Tally
end 'look'

function main() returns ExitCode
	var s = "abc"
	let promise = async look(s, b: s)
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-async-callee-writes.maxon:12:33: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-two-cells-only-one-written -->
Two `mutates` positions name one local and the callee writes only the second: the call is refused for the overlap.

```maxon
function both(mutates a String, mutates b String)
	b = "b"
	print("{a}\n")
end 'both'

function main() returns ExitCode
	var s = "ab"
	both(s, b: s)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-two-cells-only-one-written.maxon:9:13: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: a-send-of-a-copy-beside-a-writing-hand-over-takes-the-old-text -->
A message operand takes a copy of a local and a later operand hands the local by reference to a callee that overwrites it. The service receives the old text, 8 bytes, and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, text String, n Tally) returns Tally
		self.seen = try self.seen + n otherwise panic("out of range")
		return text.byteLength() as Tally
	end 'keep'
end 'Store'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = "original"
	let n = try await sink.keep(a.clone(), n: put(a)) otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
8 new
```
```exitcode
0
```

<!-- test: error.a-send-of-a-plain-operand-beside-a-writing-hand-over-is-refused -->
A message operand is the local itself, and a later operand hands the local by reference to a callee that overwrites it. A message moves its operands into the service, so the later operand uses a moved value.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, text String, n Tally) returns Tally
		self.seen = try self.seen + n otherwise panic("out of range")
		return text.byteLength() as Tally
	end 'keep'
end 'Store'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = "original"
	let n = try await sink.keep(a, n: put(a)) otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:40: use of moved value 'a': its ownership moved to parameter 'text'
```

<!-- test: a-send-after-an-operand-read-of-the-cell-and-a-reading-hand-over-runs -->
The same statement with a callee that only reads the cell lends nothing, so the send takes the record the first operand read and the cell keeps the variable usable afterwards.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, text String, n Tally) returns Tally
		self.seen = try self.seen + n otherwise panic("out of range")
		return text.byteLength() as Tally
	end 'keep'
end 'Store'

function put(mutates text String) returns Tally
	return text.byteLength() as Tally
end 'put'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = "original"
	let n = try await sink.keep(a.clone(), n: put(a)) otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
8 original
```
```exitcode
0
```

<!-- test: a-spawn-of-a-copy-beside-a-writing-hand-over-takes-the-old-text -->
A service factory operand takes a copy of a local and a later operand hands the local by reference to a callee that overwrites it. The service is built from the old text, 8 bytes, and the local holds the new one.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create(text String, n Tally) returns Self
		return Self{seen: try (text.byteLength() as Tally) + n otherwise panic("out of range")}
	end 'create'

	export function total() returns Tally
		return self.seen
	end 'total'
end 'Store'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var a = "original"
	let sink = spawn Store.create(a.clone(), n: put(a))
	let n = try await sink.total() otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
9 new
```
```exitcode
0
```

<!-- test: error.a-spawn-of-a-plain-operand-beside-a-writing-hand-over-is-refused -->
A service factory operand is the local itself, and a later operand hands the local by reference to a callee that overwrites it. A factory moves its operands into the service, so the later operand uses a moved value.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create(text String, n Tally) returns Self
		return Self{seen: try (text.byteLength() as Tally) + n otherwise panic("out of range")}
	end 'create'

	export function total() returns Tally
		return self.seen
	end 'total'
end 'Store'

function put(mutates text String) returns Tally
	text = "new"
	return 1
end 'put'

function main() returns ExitCode
	var a = "original"
	let sink = spawn Store.create(a, n: put(a))
	let n = try await sink.total() otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:42: use of moved value 'a': its ownership moved to parameter 'text'
```

<!-- test: a-spawn-after-an-operand-read-of-the-cell-and-a-reading-hand-over-runs -->
A factory operand that reads the cell and a later operand whose callee only reads it lend nothing, so the spawn takes the record.

```maxon
typealias Tally = int(0 to u64.max)

service Store has stopPolicy Drain
	var seen as Tally

	static function create(text String, n Tally) returns Self
		return Self{seen: try (text.byteLength() as Tally) + n otherwise panic("out of range")}
	end 'create'

	export function total() returns Tally
		return self.seen
	end 'total'
end 'Store'

function put(mutates text String) returns Tally
	return text.byteLength() as Tally
end 'put'

function main() returns ExitCode
	var a = "original"
	let sink = spawn Store.create(a.clone(), n: put(a))
	let n = try await sink.total() otherwise 0
	print("{n} {a}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
16 original
```
```exitcode
0
```

<!-- test: an-async-after-an-operand-read-of-the-cell-and-a-writing-hand-over-is-refused -->
A coroutine argument takes a cell-resident `var` as a message does, so a later operand that overwrites the cell is refused before the take.

```maxon
typealias Tally = int(0 to u64.max)

function work(text String, n Tally) returns Tally
	return try (text.byteLength() as Tally) + n otherwise panic("out of range")
end 'work'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var a = "original"
	let promise = async work(a, n: put(a))
	let n = await promise
	print("{n} {a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/an-async-after-an-operand-read-of-the-cell-and-a-writing-hand-over-is-refused.maxon:15:37: 'a' is borrowed by the argument 'a', which the enclosing call holds while this runs; pass a copy: 'a.clone()', or compute this first into a variable
```

<!-- test: write-based-generic-template-never-writing-its-parameter-is-accepted -->
A generic body that never reassigns its `mutates T` parameter takes a copy of the local beside it, and compares the two.

```maxon
function look(mutates a T, b T) uses T returns bool where T implements Equatable
	return a == b
end 'look'

function main() returns ExitCode
	var s = "ab"
	let same = look(s, b: s.clone())
	print("{same} {s}\n")
	return 0
end 'main'
```
```stdout
true ab
```
```exitcode
0
```

<!-- test: error.a-generic-body-passing-its-mutates-parameter-to-a-string-writer-is-refused -->
The body of a generic function passes its `mutates` parameter of type `T` to a function that writes a `String`. A `T` is not a `String`, so the body is refused where the parameter is passed, and the call that hands one local to both positions is refused for overlap.

```maxon
function replace(mutates x String)
	x = "replaced"
end 'replace'

function look(mutates a T, b T) uses T returns bool where T implements Equatable
	replace(a)
	return a == b
end 'look'

function main() returns ExitCode
	var s = "ab"
	let same = look(s, b: s)
	print("{same} {s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:7:2: argument type mismatch for 'x': expected 'String', got 'T'
error E3186: <fragment>:13:24: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-generic-template-second-position-is-judged-at-its-own-position -->
The `mutates` parameter of a generic is the second of three: the call hands it the local and copies of the local for the other two, and the body compares the three.

```maxon
function look(a T, mutates b T, c T) uses T returns bool where T implements Equatable
	return (a == b) and (b == c)
end 'look'

function main() returns ExitCode
	var s = "ab"
	let same = look(s.clone(), b: s, c: s.clone())
	print("{same} {s}\n")
	return 0
end 'main'
```
```stdout
true ab
```
```exitcode
0
```

<!-- test: error.a-generic-body-passing-its-second-parameter-to-a-string-writer-is-refused -->
The `mutates` parameter is the second of three. The body passes it to a function that writes a `String`, which a `T` is not, and each of the other two positions the call hands the same local to overlaps it.

```maxon
function replace(mutates x String)
	x = "replaced"
end 'replace'

function look(a T, mutates b T, c T) uses T returns bool where T implements Equatable
	replace(b)
	return (a == b) and (b == c)
end 'look'

function main() returns ExitCode
	var s = "ab"
	let same = look(s, b: s, c: s)
	print("{same} {s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:7:2: argument type mismatch for 'x': expected 'String', got 'T'
error E3186: <fragment>:13:24: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
error E3186: <fragment>:13:30: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-field-write-through-a-mutates-parameter-is-accepted -->
A field write through a `mutates` parameter never rebinds the caller's variable, so a sibling argument may read a field of the same variable: it reads the old 1, and the field holds 2.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates box Box, seen Tally) returns Tally
	box.n = try box.n + seen otherwise panic("out of range")
	return seen
end 'bump'

function main() returns ExitCode
	var a = Box.create(1) as Box
	let k = bump(a, seen: a.n)
	print("{k} {a.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: write-based-field-write-through-a-mutable-unique-parameter-is-accepted -->
A field write through a `mutates` parameter of a noncopyable record never rebinds the caller's variable, so a sibling argument may read a field of the same variable: it reads the old 1, and the field holds 2.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

function bump(mutates token Token, seen Tally) returns Tally
	token.n = try token.n + seen otherwise panic("out of range")
	return seen
end 'bump'

function main() returns ExitCode
	var t = Token.create(1)
	let k = bump(t, seen: t.n)
	print("{k} {t.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: write-based-transitive-append-through-a-forward-is-refused -->
A write-through that rebinds the cell travels along the forwarding edge like a reassignment: `outer` forwards its parameter to a callee that appends to it.

```maxon
typealias Tally = int(0 to u64.max)

function inner(mutates x String)
	x = "{x}!"
end 'inner'

function outer(mutates a String, b String) returns Tally
	inner(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-transitive-append-through-a-forward-is-refused.maxon:15:22: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-forwarding-to-a-function-value-position-the-callee-may-write-is-refused -->
A parameter handed to a `mutates` position of a function value is written by the unknown body the value may name, so a plain argument that names the same local overlaps it.

```maxon
typealias Tally = int(0 to u64.max)

typealias Editor = function(mutates String)

function shout(mutates x String)
	x = "replaced"
end 'shout'

function outer(mutates a String, edit Editor, b String) returns Tally
	edit(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, edit: shout, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-forwarding-to-a-function-value-position-the-callee-may-write-is-refused.maxon:17:35: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-forwarding-to-a-by-value-position-of-a-function-value-writes-nothing -->
A by-value position of a function value cannot write the caller's cell, whatever body the value names.

```maxon
typealias Tally = int(0 to u64.max)

typealias Reader = function(String)

function peek(x String)
	print("{x}\n")
end 'peek'

function pick() returns Reader
	return peek
end 'pick'

function outer(mutates a String, read Reader, b String) returns Tally
	read(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	var s = "abc"
	print("{outer(s, read: pick(), b: s.clone())}\n")
	return 0
end 'main'
```
```stdout
abc
3
```
```exitcode
0
```

<!-- test: write-based-forwarding-to-an-interface-requirement-position-is-refused -->
A parameter handed to a `mutates` position of an interface requirement is written by a conformer the call may reach, so a plain argument that names the same local overlaps it.

```maxon
typealias Tally = int(0 to u64.max)

interface Editor
	function edit(mutates text String)
end 'Editor'

type Replacer implements Editor
	export var tag = "replacer"

	static function create() returns Self
		return Self{}
	end 'create'

	function edit(mutates text String)
		text = "replaced"
	end 'edit'
end 'Replacer'

function outer(mutates a String, e Editor, b String) returns Tally
	e.edit(a)
	return b.byteLength() as Tally
end 'outer'

function main() returns ExitCode
	let r = Replacer.create()
	var s = "abc"
	print("{outer(s, e: r, b: s)}\n")
	print("{r.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-forwarding-to-an-interface-requirement-position-is-refused.maxon:28:28: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-nested-outer-written-inner-not -->
`f(s, b: g(s))`: the outer call overwrites its cell and the inner call only reads its own, so the outer lend is read by the inner argument.

```maxon
typealias Tally = int(0 to u64.max)

function f(mutates a String, k Tally) returns Tally
	a = "replaced"
	return k
end 'f'

function g(mutates x String) returns Tally
	return x.byteLength() as Tally
end 'g'

function main() returns ExitCode
	var s = "abc"
	print("{f(s, k: g(s))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-nested-outer-written-inner-not.maxon:15:20: 's' is borrowed by the argument 's', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: write-based-nested-inner-written-outer-not -->
The inner call overwrites its cell and the outer only reads its own: the outer cell is a read of the local before the inner write.

```maxon
typealias Tally = int(0 to u64.max)

function f(mutates a String, k Tally) returns Tally
	return try (a.byteLength() as Tally) + k otherwise panic("out of range")
end 'f'

function g(mutates x String) returns Tally
	x = "replaced"
	return 1
end 'g'

function main() returns ExitCode
	var s = "abc"
	print("{f(s, k: g(s))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-nested-inner-written-outer-not.maxon:15:20: 's' is borrowed by the argument 's', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: write-based-nested-both-written -->
Both calls overwrite their cells; the outer cell is lent across the inner call, so the statement is refused.

```maxon
typealias Tally = int(0 to u64.max)

function f(mutates a String, k Tally) returns Tally
	a = "outer"
	return k
end 'f'

function g(mutates x String) returns Tally
	x = "inner"
	return 1
end 'g'

function main() returns ExitCode
	var s = "abc"
	print("{f(s, k: g(s))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-nested-both-written.maxon:16:20: 's' is borrowed by the argument 's', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: write-based-tuple-assignment-writes-both-cells -->
A tuple assignment to two `mutates` parameters reassigns each, and a plain argument that names the first local overlaps it.

```maxon
typealias Tally = int(0 to u64.max)

function swapped(mutates a String, mutates b String, c String) returns Tally
	(a, b) = (b.clone(), a.clone())
	return c.byteLength() as Tally
end 'swapped'

function main() returns ExitCode
	var s = "abc"
	var t = "de"
	print("{swapped(s, b: t, c: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-tuple-assignment-writes-both-cells.maxon:12:30: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-assignment-in-a-try-handler-writes-the-cell -->
An assignment inside a `try ... otherwise` handler is a write of the parameter.

```maxon
typealias Tally = int(0 to u64.max)

enum Fault implements Error
	broken
end 'Fault'

function mayFail(n Tally) throws Fault
	if n > 0 'fails'
		throw Fault.broken
	end 'fails'
end 'mayFail'

function recover(mutates a String, b String) returns Tally
	try mayFail(1) otherwise 'handler'
		a = "recovered"
	end 'handler'
	return b.byteLength() as Tally
end 'recover'

function main() returns ExitCode
	var s = "abc"
	print("{recover(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-assignment-in-a-try-handler-writes-the-cell.maxon:23:24: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-assignment-in-a-match-arm-writes-the-cell -->
An assignment in a `match` arm is a write of the parameter.

```maxon
typealias Tally = int(0 to u64.max)

function pick(mutates a String, b String, n Tally) returns Tally
	match n 'arms'
		1 then a = "one"
		default then print("other\n")
	end 'arms'
	return b.byteLength() as Tally
end 'pick'

function main() returns ExitCode
	var s = "abc"
	print("{pick(s, b: s, n: 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-assignment-in-a-match-arm-writes-the-cell.maxon:14:21: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-assignment-in-a-loop-body-writes-the-cell -->
An assignment inside a loop body is a write of the parameter.

```maxon
typealias Tally = int(0 to u64.max)

function spin(mutates a String, b String) returns Tally
	for i in 0 upto 2 'loop'
		a = "spun {i}"
	end 'loop'
	return b.byteLength() as Tally
end 'spin'

function main() returns ExitCode
	var s = "abc"
	print("{spin(s, b: s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/write-based-assignment-in-a-loop-body-writes-the-cell.maxon:13:21: 's' and 's' overlap, and 's' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 's.clone()', or pass separate values
```

<!-- test: write-based-isolated-occupant-at-a-send-beside-a-by-reference-hand-over-is-sent -->
A record sent to a service as a copy, in the same call as a by-reference hand-over of its own variable that only reads it, is sent: the service reads the copy.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes box Box, n Tally) returns Tally
		let touched = box.n
		self.seen = try self.seen + n + touched otherwise panic("out of range")
		return 1
	end 'keep'
end 'Store'

function look(mutates box Box) returns Tally
	return box.n
end 'look'

function main() returns ExitCode
	let sink = spawn Store.create()
	var a = Box.create(1) as Box
	let n = try await sink.keep(a.clone(), n: look(a)) otherwise 0
	print("{n}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: write-based-write-through-keeps-a-pending-field-read-alive -->
A callee that replaces a String field of a noncopyable record while a sibling argument holds a copy of that field leaves the copy intact: it counts the old 8 bytes while the field holds the new text.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'
end 'Token'

function rename(mutates token Token, seen String) returns Tally
	token.label = "renamed"
	return seen.byteLength() as Tally
end 'rename'

function main() returns ExitCode
	var t = Token.create("original")
	let k = rename(t, seen: t.label.clone())
	print("{k} {t.label}\n")
	return 0
end 'main'
```
```stdout
8 renamed
```
```exitcode
0
```

<!-- test: write-based-method-by-reference-parameter-reading-twin-is-accepted -->
A method whose `mutates` parameter is only read takes a copy of the same variable as a plain argument.

```maxon
typealias Tally = int(0 to u64.max)

type Gauge
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function look(mutates by Tally, other Tally) returns Tally
		return try by + other + self.n otherwise panic("out of range")
	end 'look'
end 'Gauge'

function main() returns ExitCode
	let g = Gauge.create()
	var level = 4 as Tally
	print("{g.look(level, other: level.clone())}\n")
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: a-ternary-with-a-reading-arm-and-a-writing-arm-is-accepted -->
A read in one arm of a conditional expression and a by-reference write in the other are accepted: only the taken arm runs, so the read counts the old 8 bytes and nothing writes the local.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var a = "original"
	let c = true
	let n = (a.byteLength() as Tally) if c else put(a)
	print("{n} {a}\n")
	return 0
end 'main'
```
```stdout
8 original
```
```exitcode
0
```

<!-- test: error.a-view-argument-is-held-while-a-later-argument-rewrites-its-array -->
`show` takes a view of `b` and then `wipe(b)` replaces `b`. The view is held until the call, so the later argument that writes `b` is refused as it is for a `String` read out of `b`.
```maxon
typealias Names = Array with String

function wipe(mutates a Names) returns String
	a = Names.create(0)
	a.push("other{3}")
	return "w"
end 'wipe'

function show(v ArrayView with String, w String) returns String
	return "{try v.get(1) otherwise "none"} {v.count()} {w}"
end 'show'

function main() returns ExitCode
	var b = Names.create(0)
	b.push("element{1}")
	b.push("second{2}")
	print("{show(b.slice(0, endIndex: 2), w: wipe(b))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-argument-is-held-while-a-later-argument-rewrites-its-array.maxon:18:48: 'b' is borrowed by the argument 'b', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: error.a-borrowed-result-of-self-is-held-while-a-later-argument-changes-self -->
`self.firstName()` lends the place `self.name`, and `self.stop()` replaces it while the call holds it. Both calls are refused as `self.show(self.name, n: self.stop())` is.
```maxon
type Box
	var name as String

	static function make(consumes name String) returns Box
		return Box{name: name}
	end 'make'

	function firstName() returns borrowed String
		return name
	end 'firstName'

	function stop(mutates self) returns Count
		self.name = "replaced{2}"
		return 1
	end 'stop'

	function show(s String, n Count) returns String
		return "{s} {n}"
	end 'show'

	function go(mutates self)
		print("{self.show(self.firstName(), n: self.stop())}\n")
		print("{join(self.firstName(), n: self.stop())}\n")
	end 'go'
end 'Box'

function join(s String, n Count) returns String
	return "{s} {n}"
end 'join'

function main() returns ExitCode
	var b = Box.make("original{1}")
	b.go()
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-borrowed-result-of-self-is-held-while-a-later-argument-changes-self.maxon:23:42: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.firstName().clone()', or compute this first into a variable
error E3186: specs/regions-byref-order/error.a-borrowed-result-of-self-is-held-while-a-later-argument-changes-self.maxon:24:37: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.firstName().clone()', or compute this first into a variable
```

<!-- test: error.a-borrowed-result-of-self-passed-to-a-function-is-held-while-a-later-argument-changes-self -->
`join(self.firstName(), n: self.stop())` holds the place `self.name` that `firstName` lends while `stop` replaces it, as `join(self.name, n: self.stop())` does.
```maxon
type Box
	var name as String

	static function make(consumes name String) returns Box
		return Box{name: name}
	end 'make'

	function firstName() returns borrowed String
		return name
	end 'firstName'

	function stop(mutates self) returns Count
		self.name = "replaced{2}"
		return 1
	end 'stop'

	function show(s String, n Count) returns String
		return "{s} {n}"
	end 'show'

	function go(mutates self)
		print("{join(self.firstName(), n: self.stop())}\n")
	end 'go'
end 'Box'

function join(s String, n Count) returns String
	return "{s} {n}"
end 'join'

function main() returns ExitCode
	var b = Box.make("original{1}")
	b.go()
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-borrowed-result-of-self-passed-to-a-function-is-held-while-a-later-argument-changes-self.maxon:23:37: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.firstName().clone()', or compute this first into a variable
```

<!-- test: error.a-view-of-a-lent-let-is-held-while-a-later-argument-replaces-what-the-let-is-lent-from -->
`a` is lent `h.names` by `items`, and the view of `a` passed to `show` is held while `wipe(h)` replaces `h`, so the call would read freed elements.
```maxon
typealias Names = Array with String

type Shelf
	var names as Names

	static function make() returns Shelf
		var n = Names.create(0)
		n.push("shelf{1}")
		return Shelf{names: n}
	end 'make'

	function items() returns borrowed Names
		return names
	end 'items'
end 'Shelf'

function wipe(mutates s Shelf) returns String
	s = Shelf.make()
	return "w"
end 'wipe'

function show(v ArrayView with String, w String) returns String
	return "{try v.get(0) otherwise "none"} {w}"
end 'show'

function main() returns ExitCode
	var h = Shelf.make()
	let a = h.items()
	print("{show(try a.slice(0, endIndex: 1) otherwise panic("short"), w: wipe(h))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-of-a-lent-let-is-held-while-a-later-argument-replaces-what-the-let-is-lent-from.maxon:30:77: 'h' is lent to 'a', and 'a' is passed to this call as well, so 'h' cannot be changed or moved here; change it after the last use of 'a', or copy what 'a' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-view-a-try-falls-back-to-is-held-while-a-later-argument-replaces-the-fallback-array -->
The first argument is a view of `a` on a success and of `fb` on a failure, and `wipe(fb)` replaces `fb` while the call holds that view.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function wipe(mutates n Names) returns Count
	n = names("w")
	return 1
end 'wipe'

function show(v ArrayView with String, n Count) returns String
	return "{try v.get(1) otherwise "none"} {n}"
end 'show'

function main() returns ExitCode
	let a = names("a")
	var fb = names("f")
	print("{show(try a.slice(0, endIndex: 5) otherwise (try fb.slice(0, endIndex: 2) otherwise panic("short")), n: wipe(fb))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-a-try-falls-back-to-is-held-while-a-later-argument-replaces-the-fallback-array.maxon:23:118: 'fb' is borrowed by the argument 'fb', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: error.a-view-of-a-borrowed-result-is-held-while-a-later-argument-changes-its-lender -->
The first argument is a view of what `h.list()` lends, which lies in `h`, and `wipe(h)` replaces `h.names` while the call holds it.
```maxon
typealias Names = Array with String

type Holder
	export var names as Names

	static function make(consumes names Names) returns Holder
		return Holder{names: names}
	end 'make'

	function list() returns borrowed Names
		return names
	end 'list'
end 'Holder'

function wipe(mutates h Holder) returns Count
	h.names = Names.create(0)
	return 1
end 'wipe'

function show(v ArrayView with String, n Count) returns String
	return "{try v.get(1) otherwise "none"} {n}"
end 'show'

function main() returns ExitCode
	var n = Names.create(0)
	n.push("a{1}")
	n.push("b{2}")
	var h = Holder.make(n)
	print("{show(try h.list().slice(0, endIndex: 2) otherwise panic("short"), n: wipe(h))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-of-a-borrowed-result-is-held-while-a-later-argument-changes-its-lender.maxon:30:84: 'h' is borrowed by the argument 'h', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: error.a-view-of-a-field-of-self-is-held-while-a-later-argument-changes-self -->
The first argument is a view of `self.names`, and `self.wipe()` replaces that field while the call holds the view: the view lies in what the change replaces, so it is not the hold of `self` whole that a change leaves in place.
```maxon
typealias Names = Array with String

function show(v ArrayView with String, n Count) returns String
	return "{try v.get(1) otherwise "none"} {n}"
end 'show'

type Box
	var names as Names

	static function make(consumes names Names) returns Box
		return Box{names: names}
	end 'make'

	function wipe(mutates self) returns Count
		self.names = Names.create(0)
		return 1
	end 'wipe'

	function run(mutates self) returns String
		return show(try self.names.slice(0, endIndex: 2) otherwise panic("short"), n: self.wipe())
	end 'run'
end 'Box'

function main() returns ExitCode
	var n = Names.create(0)
	n.push("a{1}")
	n.push("b{2}")
	var b = Box.make(n)
	print("{b.run()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-of-a-field-of-self-is-held-while-a-later-argument-changes-self.maxon:21:81: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: error.a-borrowed-result-of-self-as-a-receiver-is-held-while-its-argument-changes-self -->
`self.firstName()` lends the place `self.name`, which is the receiver of `contains`, and `self.stop()` replaces it while the call holds it.
```maxon
type Box
	var name as String

	static function make(consumes name String) returns Box
		return Box{name: name}
	end 'make'

	function firstName() returns borrowed String
		return name
	end 'firstName'

	function stop(mutates self) returns String
		self.name = "replaced{2}"
		return "r"
	end 'stop'

	function check(mutates self) returns bool
		return self.firstName().contains(self.stop())
	end 'check'
end 'Box'

function main() returns ExitCode
	var b = Box.make("first{1}")
	print("{b.check()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-borrowed-result-of-self-as-a-receiver-is-held-while-its-argument-changes-self.maxon:19:36: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.firstName().clone()', or compute this first into a variable
```

<!-- test: error.a-borrowed-result-of-a-view-is-held-by-an-interpolation-while-a-later-part-replaces-the-array -->
The first part is what `second` lends from a view of `a`, and the part after it replaces `a` before the string is joined.
```maxon
typealias Names = Array with String

function second(v ArrayView with String) returns borrowed String
	return try v.get(1) otherwise panic("short")
end 'second'

function wipe(mutates n Names) returns Count
	n = Names.create(0)
	return 1
end 'wipe'

function main() returns ExitCode
	var a = Names.create(0)
	a.push("a{1}")
	a.push("b{2}")
	print("{second(try a.slice(0, endIndex: 2) otherwise panic("short"))} {wipe(a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-borrowed-result-of-a-view-is-held-by-an-interpolation-while-a-later-part-replaces-the-array.maxon:17:78: 'a' is borrowed by the part 'a' of an enclosing string, which holds it until the string is joined after its last part; interpolate a copy: 'second(try a.slice(0, endIndex: 2) otherwise panic("short")).clone()', or compute this first into a variable
```

<!-- test: error.a-view-an-extension-method-gives-is-held-while-a-later-argument-replaces-the-array -->
`a.head()` gives a view of `a`, and `wipe(a)` replaces `a` while the call holds it.
```maxon
typealias Names = Array with String

extension Array
	function head() returns ArrayView with Element
		return try self.slice(0, endIndex: 1) otherwise panic("short")
	end 'head'
end 'Array'

function wipe(mutates n Names) returns Count
	n = Names.create(0)
	return 1
end 'wipe'

function show(v ArrayView with String, n Count) returns String
	return "{try v.get(0) otherwise "none"} {n}"
end 'show'

function main() returns ExitCode
	var a = Names.create(0)
	a.push("a{1}")
	print("{show(a.head(), n: wipe(a))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-view-an-extension-method-gives-is-held-while-a-later-argument-replaces-the-array.maxon:22:33: 'a' is borrowed by the argument 'a', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: error.a-lent-view-that-falls-back-to-a-view-is-held-while-a-later-argument-replaces-its-array -->
The first argument is the view `h.view(0)` lends, or on a failure a view of `short`, and `wipe(short)` replaces `short` while the call holds it.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

type Holder
	var v as ArrayView with String

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v}
	end 'make'

	function view(k Count) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Holder'

function wipe(mutates n Names) returns Count
	n = names("w")
	return 1
end 'wipe'

function show(v ArrayView with String, n Count) returns String
	return "{try v.get(1) otherwise "none"} {n}"
end 'show'

function main() returns ExitCode
	let long = names("l")
	var short = names("s")
	let h = Holder.make(long)
	print("{show(try h.view(0) otherwise (try short.slice(0, endIndex: 2) otherwise panic("short")), n: wipe(short))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-byref-order/error.a-lent-view-that-falls-back-to-a-view-is-held-while-a-later-argument-replaces-its-array.maxon:37:107: 'short' is borrowed by the argument 'short', which the enclosing call holds while this runs; compute this first into a variable
```
