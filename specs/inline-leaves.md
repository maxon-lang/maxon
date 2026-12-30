---
feature: inline-leaves
status: experimental
keywords: [optimizer, inliner, leaf, codegen, panic, runtime]
category: codegen
---
# Inlining Tiny Leaf Functions

## Documentation

A call to a tiny leaf function may be replaced by a copy of the function's body, and a program cannot tell the difference: the exit code, the output and the stack trace are those of the program with the call left standing. A leaf is a function whose body makes no call (a call on a path taken only when a guard refuses is allowed), declares no `mutates` parameter, is not recursive and is small. A function that makes calls only to leaves is a leaf in its turn once those are folded into it, so a chain of helpers folds from the innermost out, and a body is never grown past the size of one leaf by it.

A function that throws is a leaf too: its site is a `try`, and the thrown case still reaches the caller's `otherwise`. A function that returns a pair, a value of a generic type's concrete field, a float or a narrow integer is folded as any other. A generic type's accessor that hands back a concrete field is a leaf; one that hands back a value of the type parameter is not, because a value of the type parameter may be managed and so is copied by a call.

A function whose body is one call to a managed container's own accessor, such as `Array.isEmpty`, and a function that loops over an `Array with Integer`, call nothing once the container's primitives are expanded, so they are leaves too. The same loop over an `Array with Byte` keeps a call and is not.

A function with exactly one call site is folded whatever its size: see `inline-called-once.md`, which also holds the stack-trace cases both rules share. A fold never changes what a panic prints.

## Tests

## Tests

<!-- test: a-pure-leaf-is-inlined -->
A `regMaskContains`-shaped leaf: a ranged parameter, a shift and a mask, called from a loop. The mask 5 has bits 0 and 2 set, so two of the eight iterations count.

```maxon
typealias RegNum = int(0 to 63)

typealias RegMask = int(0 to u64.max)

function maskContains(mask RegMask, regNum RegNum) returns bool
	return ((mask shr regNum) and 1) != 0
end 'maskContains'

function main() returns ExitCode
	let mask = 5
	var count = 0 as Count
	var i = 0 as Count
	while i < 8 'each'
		if maskContains(mask, regNum: i as RegNum) 'set'
			count = try count + 1 otherwise panic("out of range")
		end 'set'
		i = i + 1
	end 'each'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-sum-that-may-not-fit-a-leafs-parameter-is-refused -->
The argument is the sum of two `Percent`s, a value that wears `Percent` without proving it, handed to a leaf whose parameter is a `Percent`. No guard at the callee's entry catches it at run time: the sum is refused where it is written (E3057), and the answer is a `try` or a check that rules the overflow out.

```maxon
typealias Percent = int(1 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let low = try (CommandLine.args().count() + 59) as Percent otherwise 1
	return clampPct(low + low) as ExitCode
end 'main'
```
```maxoncstderr
error E3057: <fragment>:10:22: the result of '+' may be above the maximum of Percent, 100; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.an-argument-whose-range-lies-outside-a-leafs-parameter-is-refused -->
`blend` is called twice. The first call passes literals the `Stride` range contains. In the second, `p` is the sum of five `Stride`s, a value of `int(5 to 20)`, which `Stride` (`int(1 to 4)`) holds none of: the call is refused where it is written (E3005), with the cast `as Stride` named as the way to convert it.

```maxon
typealias Word = bits(64)

typealias Stride = int(1 to 4)

function blend(a Word, b Word, p Stride, q Stride, r Stride) returns Word
	let x = (a shl p) xor (b shr q)
	let y = (b shl q) xor (a shr r)
	let z = (x and y) or (x xor y)
	return (z shl r) xor ((x shr p) and (y shr q))
end 'blend'

function main() returns ExitCode
	let s = (CommandLine.args().count() + 1) as Stride
	let wide = s + s + s + s + s
	if blend(0xF0, b: 0x0F, p: 1, q: 2, r: 3) != 3864 'proven'
		return 2
	end 'proven'
	if blend(0xF0, b: 0x0F, p: wide, q: 2, r: 3) == 0 'zero'
		return 3
	end 'zero'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:5: Value 5 is outside the range of 'Stride' (int(1 to 4)) — 'Stride' does not hold every value of 'int(5 to 20)': cast it with 'as Stride', which fails or converts a value outside 'Stride', or give it a type that 'Stride' holds
```

<!-- test: a-leaf-with-a-store-is-copied-whole -->
A `ValueMinter.mint`-shaped leaf, which reads a field, adds one and writes it back, has a store and no panic. It is called three times in one block, and each call reads the value the one before it wrote.

```maxon
typealias Integer = int(i64.min to i64.max)

type Minter
	export var next as Integer

	static function create() returns Self
		return Self{next: 0}
	end 'create'

	function mint(mutates self) returns Integer
		let id = self.next
		self.next = try self.next + 1 otherwise panic("out of range")
		return id
	end 'mint'
end 'Minter'

function main() returns ExitCode
	var m = Minter.create()
	let a = m.mint()
	let b = m.mint()
	let c = m.mint()
	return try (a + b + c + 39) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-leaf-with-a-store-and-a-panic-is-inlined -->
`record` writes a field and takes a ranged parameter. It is called twice, so the store runs once per call and the answer is the difference of the two levels.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Percent = int(0 to 100)

type Meter
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'

	function record(mutates self, p Percent) returns Integer
		self.level = try self.level + (p as Integer) otherwise panic("out of range")
		return self.level
	end 'record'
end 'Meter'

function main() returns ExitCode
	var m = Meter.create()
	let first = m.record(40)
	let second = m.record(2)
	return try (second - first + 40) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-identity-leaf-returns-its-argument -->
`return a`: the result is the parameter itself, so a folded call carries the argument's value through.

```maxon
typealias Integer = int(i64.min to i64.max)

function identity(a Integer) returns Integer
	return a
end 'identity'

function main() returns ExitCode
	return try identity(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-void-leaf -->
The void leaf writes the caller’s `total` through a `mutates` parameter. Inlining must preserve both writes even though the calls return no value.

```maxon
typealias Integer = int(i64.min to i64.max)

function bump(n Integer, mutates total Integer)
	total = try total + n otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var total = 0 as Integer
	bump(40, total: total)
	bump(2, total: total)
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: two-returns -->
A branchy leaf with two `return`s hands each call the value of the exit it took. Two sites in one block as well.

```maxon
typealias Integer = int(i64.min to i64.max)

function pick(a Integer) returns Integer
	if a > 10 'big'
		return 4
	end 'big'
	return 2
end 'pick'

function main() returns ExitCode
	return try (pick(50) * 10 + pick(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-recursive-tiny-function-is-not-inlined -->
A self-call is a call, so the function is not a leaf and nothing is folded, into its caller or into itself. It still runs.

```maxon
typealias Integer = int(i64.min to i64.max)

function countDown(n Integer) returns Integer
	if n <= 0 'done'
		return 0
	end 'done'
	return try countDown(n - 1) + 1 otherwise panic("out of range")
end 'countDown'

function main() returns ExitCode
	return try countDown(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-throwing-tiny-function-is-inlined -->
A throwing body leaves through its error and its sites are `try`s, so the caller's `otherwise` still sees the success value or the thrown case, whichever way the body left.

```maxon
typealias Integer = int(i64.min to i64.max)

enum HalveError implements Error
	negative
	tooLarge
end 'HalveError'

function halve(n Integer) returns Integer throws HalveError
	if n < 0 'negative'
		throw HalveError.negative
	end 'negative'
	if n > 1000 'large'
		throw HalveError.tooLarge
	end 'large'
	return n / 2
end 'halve'

function classify(n Integer) returns Integer
	let half = try halve(n) otherwise (e) 'refused'
		match e 'which'
			negative then return 1000
			tooLarge then return 2000
		end 'which'
	end 'refused'
	return half
end 'classify'

function main() returns ExitCode
	let direct = try halve(84) otherwise 0
	if direct != 42 'directWrong'
		return 1
	end 'directWrong'
	if classify(10) != 5 'successWrong'
		return 2
	end 'successWrong'
	if classify(-3) != 1000 'negativeWrong'
		return 3
	end 'negativeWrong'
	if classify(5000) != 2000 'largeWrong'
		return 4
	end 'largeWrong'
	return direct as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-generic-leaf -->
A `Map.count`-shaped accessor on a type declared with `uses`, reached from two instantiations. It reads a field of a concrete type, and that is the whole difference from `get() returns T`: handing back the type parameter copies a value that may be managed, which is a call, and a body with a call is not a leaf. So the accessor that folds is one whose answer is concrete, however generic the record holding it is.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

type Box uses T
	export var value as T
	export var weight as Integer

	static function create(v T, weight Integer) returns Self where T implements Copyable
		return Self{value: v.clone(), weight: weight}
	end 'create'

	function weightOf() returns Integer
		return self.weight
	end 'weightOf'
end 'Box'

typealias IntBox = Box with Integer

typealias ByteBox = Box with Byte

function main() returns ExitCode
	let a = IntBox.create(7, weight: 40)
	let b = ByteBox.create(2 as Byte, weight: 2)
	return try (a.weightOf() + b.weightOf()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-byte-typed-leaf -->
A narrow integer parameter: the parameter is a `Byte`, and the leaf is pure.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

function doubled(b Byte) returns Integer
	return b + b
end 'doubled'

function main() returns ExitCode
	return try doubled(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-float-leaf -->
An `f64` parameter and an `f64` return travel through a folded call as through a plain one.

```maxon
function scale(x Real) returns Real
	return x * 2.0
end 'scale'

function main() returns ExitCode
	return try trunc(scale(21.0)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: a-function-whose-calls-are-all-spliced-away-is-a-leaf-in-the-next-round -->
`inner` is a leaf and folds into `outer`. `outer` held a call before that, and holds none after, so it is a leaf in turn and folds into `main` too.

```maxon
typealias Integer = int(i64.min to i64.max)

function inner(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'inner'

function outer(a Integer) returns Integer
	return try inner(a) * 2 otherwise panic("out of range")
end 'outer'

function main() returns ExitCode
	return try outer(20) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-accessor-that-becomes-a-leaf-after-the-managed-rewrite-is-inlined -->
`Array.isEmpty`'s whole body is one call to the container's own count, which is a single load once the container's primitives are expanded. Both call sites fold, so `main` holds no call to `Array.isEmpty`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	if not a.isEmpty() 'startsEmpty'
		return 1
	end 'startsEmpty'
	a.push(42)
	if a.isEmpty() 'nowHoldsOne'
		return 2
	end 'nowHoldsOne'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-whole-loop-over-an-array-becomes-a-leaf -->
The same reaches further than the `count` accessors: a `for v in a` over a concrete `Array with Integer` calls nothing, so a function whose only calls were the loop's own element access is a leaf too. `total` folds into `main`, frame and all.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function total(a IntArray) returns Integer
	var t = 0 as Integer
	for v in a 'each'
		t = try t + v otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(20)
	a.push(22)
	return try total(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.an-element-sum-that-may-not-fit-a-leafs-parameter-is-refused -->
The argument is an element of an array added to itself: the element is a `Percent`, and `v + v` wears `Percent` without proving it. No guard at the callee's entry catches it at run time: the sum is refused where it is written (E3057).

```maxon
typealias Percent = int(0 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let a = [60 as Percent, 50 as Percent]
	var last = 0 as Percent
	for v in a 'each'
		last = clampPct(v + v)
	end 'each'
	return last as ExitCode
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:21: the result of '+' may be above the maximum of Percent, 100; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: a-panic-inside-a-body-spliced-twice-reports-its-range-check -->
`clampPct` is a leaf spliced into `doubled`; `doubled` then holds no call, is taken for a leaf in the next round and is spliced into `main`'s two sites. The `Percent` check of `clampPct` fires in the twice-spliced copy at the third value, `60`, whose double is `120`, and the program ends with the panic and exit code 2.

```maxon
typealias Percent = int(0 to 100)

typealias Doubled = int(0 to 200)

function clampPct(x Doubled) returns Percent
	return try x as Percent otherwise panic("out of range")
end 'clampPct'

function doubled(x Percent) returns Percent
	return clampPct(x + x)
end 'doubled'

function main() returns ExitCode
	let values = [20 as Percent, 30 as Percent, 60 as Percent]
	var last = 0 as Percent
	for v in values 'each'
		last = doubled(v)
	end 'each'
	let again = doubled(last)
	return again as ExitCode
end 'main'
```
```exitcode
2
```
```stderr
panic at <fragment>:7: out of range
```

<!-- test: a-pair-leaf-with-two-returns-gives-the-same-pair-through-either-exit -->
`pick` returns a pair on two exits. Its pair must come back the same through either one, whether `pick` is a call or is folded.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerPair = (Integer, Integer)

function pick(flag Integer, a Integer, b Integer) returns IntegerPair
	if flag > 0 'first'
		return (try a + 1 otherwise panic("out of range"), b)
	end 'first'
	return (b, try a + 2 otherwise panic("out of range"))
end 'pick'

function main() returns ExitCode
	var lo = 1 as Integer
	var hi = 2 as Integer
	for step in 0 upto 100 'rounds'
		let (x, y) = pick(step - 50, a: lo, b: hi)
		lo = y
		hi = x
	end 'rounds'
	let (p, q) = pick(lo, a: hi, b: lo)
	return ((try p + q otherwise panic("out of range")) and 127) as ExitCode
end 'main'
```
```exitcode
27
```

<!-- test: error.an-inlined-element-of-a-let-literal-outside-the-callee-range-is-refused -->
The element of a `let` literal is checked at each use like the literal it was written as, whichever way the loop over it is expanded: `101` reaches `clampPct`'s `Percent` slot and is refused where it is written.
```maxon
typealias Percent = int(0 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let a = [101]
	var last = 0 as Percent
	for v in a 'each'
		last = clampPct(v)
	end 'each'
	return last as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: Value 101 is outside the range of 'Percent' (int(0 to 100)) — 'Percent' does not hold every value of 'int(101 to 101)': cast it with 'as Percent', which fails or converts a value outside 'Percent', or give it a type that 'Percent' holds
```

<!-- test: a-loop-whose-element-access-keeps-a-slow-arm-is-not-a-leaf -->
**The control, and it is the same source as `a-whole-loop-over-an-array-becomes-a-leaf` with one type changed.** A `Byte` element keeps a call in the loop's element access, so `totalBytes` is not a leaf and `main` calls it. What the order decides is which bodies stop holding a call, not what a leaf is.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bytes = Array with Byte

function totalBytes(b Bytes) returns Integer
	var t = 0 as Integer
	for v in b 'each'
		t = try t + (v as Integer) otherwise panic("out of range")
	end 'each'
	return t
end 'totalBytes'

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(20 as Byte)
	b.push(22 as Byte)
	return try totalBytes(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

