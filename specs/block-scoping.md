---
feature: block-scoping
status: stable
keywords: [scope, scoping, variable, block, lifetime]
category: semantics
---

## Documentation

### Overview

Variables declared inside a block are scoped to that block. They are not accessible after the block ends. This applies to all block constructs: `if`, `while`, `for`, and `match`.

Loop iterator variables in `for` loops are also scoped to the loop body and are immutable.

### If Blocks

```text
if condition 'check'
  var x = 42 as Count
end 'check'
// x is not accessible here
```

### For Loops

The iterator variable is immutable and scoped to the loop body:

```text
let arr = [1 as Count, 2, 3]
for item in arr 'loop'
  // item is immutable
  // item = 99  // error: not mutable
end 'loop'
// item is not accessible here
```

### While Loops

```text
while condition 'loop'
  var x = 42 as Count
end 'loop'
// x is not accessible here
```

## Tests

<!-- test: for-iterator-immutable -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	for item in arr 'loop'
		item = 99
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/block-scoping/for-iterator-immutable.maxon:5:3: 'item' is a let and cannot be reassigned
```

<!-- test: for-iterator-not-accessible-after -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	for x in arr 'loop'
		let y = x
	end 'loop'
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/for-iterator-not-accessible-after.maxon:7:9: Undefined variable 'x'
```

<!-- test: for-body-var-not-accessible-after -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	for item in arr 'loop'
		let inside = item
	end 'loop'
	return inside
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/for-body-var-not-accessible-after.maxon:7:9: Undefined variable 'inside'
```

<!-- test: for-destructured-immutable -->
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 32]
	for (key, value) in m 'loop'
		value = 99
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/block-scoping/for-destructured-immutable.maxon:5:3: 'value' is a let and cannot be reassigned
```

<!-- test: for-destructured-not-accessible-after -->
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 32]
	for (key, value) in m 'loop'
		let sum = key + value
	end 'loop'
	return key
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/for-destructured-not-accessible-after.maxon:7:9: Undefined variable 'key'
```

<!-- test: if-body-var-not-accessible-after -->
```maxon
function main() returns ExitCode
	if true 'check'
		let x = 42
	end 'check'
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/if-body-var-not-accessible-after.maxon:6:9: Undefined variable 'x'
```

<!-- test: if-else-body-var-not-accessible-after -->
```maxon
function main() returns ExitCode
	if false 'check'
		let x = 10
	end 'check' else 'other'
		let y = 20
	end 'other'
	return y
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/if-else-body-var-not-accessible-after.maxon:8:9: Undefined variable 'y'
```

<!-- test: while-body-var-not-accessible-after -->
```maxon
function main() returns ExitCode
	var i = 0 as Count
	while i < 3 'loop'
		let x = i
		i = i + 1
	end 'loop'
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/block-scoping/while-body-var-not-accessible-after.maxon:8:9: Undefined variable 'x'
```

<!-- test: outer-var-accessible-in-block -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	let arr = [10, 20, 12]
	for item in arr 'loop'
		sum = try sum + item otherwise panic("out of range")
	end 'loop'
	return sum
end 'main'
```
```exitcode
42
```

<!-- test: if-scope-cleanup -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var outer = IntArray.create(0)
	outer.resize(3)
	try outer.set(0, value: 10) otherwise panic("test invariant: set OOB")
	if true 'block'
		var inner = IntArray.create(0)
		inner.resize(5)
		try inner.set(0, value: 20) otherwise panic("test invariant: set OOB")
	end 'block'
	return try (try outer.get(0) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: var-redeclare-after-scope -->
```maxon
function main() returns ExitCode
	if true 'check'
		let x = 10
		if x != 10 then return 1
	end 'check'
	let x = 42
	return x
end 'main'
```
```exitcode
42
```

<!-- test: local-shadows-prior-field-access -->
### Local declared after a non-self field access on the same name
A field access like `foo.name` in an outer loop must not shadow a later
local declaration `let name = ...` in a sibling block. The hazard: a
Maxon→Standard pass that installs `varNameToStructPrefix["name"]` from the
field access and carries that mapping across blocks resolves later
references to the local `name` to the field-access tempvar holding stale
data from the outer loop. The shape that reaches it is a local declared in
a `try` success path and used in a sibling sub-block.
```maxon
typealias Kind = int(0 to 100)

typealias StringArray = Array with String

type Foo
	export var name as String
	export var kind as Kind

	static function create(s String, k Kind) returns Foo
		return Foo{name: s.clone(), kind: k}
	end 'create'
end 'Foo'

typealias FooArray = Array with Foo

function useTwo(s String, k Kind)
	print("two: '{s}' k={k}\n")
end 'useTwo'

function useOne(s String)
	print("one: '{s}'\n")
end 'useOne'

function repro(foos FooArray, names StringArray)
	for foo in foos 'fooLoop'
		useTwo(foo.name, k: foo.kind)
	end 'fooLoop'
	for i in 0 upto names.count() 'nameLoop'
		let name = names.get(i)
		let s2 = names.get(i)
		useOne(name)
		useOne(s2)
	end 'nameLoop'
end 'repro'

function main() returns ExitCode
	var foos = FooArray.create(0)
	foos.push(Foo.create("outer1", k: 1))
	foos.push(Foo.create("outer2", k: 2))
	var names = StringArray.create(0)
	names.push("inner1")
	names.push("inner2")
	repro(foos, names: names)
	return 0
end 'main'
```
```stdout
two: 'outer1' k=1
two: 'outer2' k=2
one: 'inner1'
one: 'inner1'
one: 'inner2'
one: 'inner2'
```
```exitcode
0
```
