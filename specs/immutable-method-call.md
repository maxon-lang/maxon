---
feature: immutable-method-call
status: stable
keywords: immutable, let, method, mutation
category: semantics
---
# Immutable Method Call

## Documentation

A receiver-writing method needs a place to write. The receiver-writing methods of the builtin containers are `push`, `set`, `insert`, `append`, `reserve`, `resize`, `clear`, `pop` and `remove` on an `Array`; a `String` is written by assigning an interpolation to it. A method of a declared type, `Set` among them, since `stdlib/Set.maxon` declares it, is receiver-writing when it is declared `mutates self`. Every method that only reads its receiver is legal on any binding.

A receiver-writing method is called on a `var`, on a `mutates` parameter, or on a field or an element of one. On a `let` it is refused (`E2013`: declare it with `var`), as it is on a parameter that is not `mutates`, and on a chain through a `static let` or through the result of a call, which is no variable.

A **parameter** is a borrowed reference to the caller's record, so a helper that wants to write it takes it `mutates`, or copies it into a `var` first (`parameter-mutation.md`). A `var` that is a copy of a parameter names a record of its own, and the caller's value is unchanged.

## Tests

## Tests

<!-- test: push-on-let-array-ok -->
Calling `push` on a `var` array writes the array the name denotes; a `let` array refuses it (`E2013`).

```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(42)
	return try arr.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: append-on-let-string-error -->
Reassigning a `let` string is refused (`E2013`): a `let` forbids reassigning the name.

```maxon

function main() returns ExitCode
	let s = "hello"
	s = "{s} world"
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/immutable-method-call/append-on-let-string-error.maxon:5:2: 's' is a let and cannot be reassigned
```

<!-- test: append-on-string-parameter-ok -->
A `String` parameter taken `mutates` may be written: the record it denotes is the caller's `var`, and the caller sees the change.

```maxon
typealias Integer = int(i64.min to i64.max)

function grow(mutates s String) returns Integer
	s = "{s}XY"
	return s.byteLength()
end 'grow'

function main() returns ExitCode
	var t = "ab"
	return try grow(t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: push-on-let-alias-of-parameter-ok -->
A parameter is borrowed, so the helper copies it into a `var` and pushes onto the copy: the copy has one element and the caller's `v` is unchanged.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(p IntArray) returns Integer
	var a = p.clone()
	a.push(9)
	return a.count()
end 'grow'

function main() returns ExitCode
	let v = IntArray.create(0)
	return try grow(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: insert-on-let-set-ok -->
A `Set` is a type the compiler compiles: `insert` is an ordinary declared method whose body writes `self`, and it writes the set a `var` receiver names.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function main() returns ExitCode
	var s = IntSet.create()
	s.insert(1)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: insert-on-var-set-ok -->
The same call on a `var` Set writes it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function main() returns ExitCode
	var s = IntSet.create()
	s.insert(1)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: remove-on-let-set-ok -->
The `remove` half of the same ruling: `remove` is a write the `var` receiver takes even when it answers false.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function main() returns ExitCode
	var s = IntSet.create()
	let gone = s.remove(1)
	if gone 'g'
		return 1
	end 'g'
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: remove-on-var-set-ok -->
The set is empty, so `remove` on a `var` answers false and the count is zero.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function main() returns ExitCode
	var s = IntSet.create()
	let gone = s.remove(1)
	if gone 'g'
		return 1
	end 'g'
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: contains-on-let-set-ok -->
A read-only `Set` method on a `let` receiver is fine.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function main() returns ExitCode
	let s = IntSet.create()
	let has = s.contains(1)
	if has 'h'
		return 1
	end 'h'
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: set-on-let-array-ok -->
Calling `set` on a `var` array writes the element.

```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(1)
	try arr.set(0, value: 99) otherwise panic("test invariant: set OOB")
	return try (try arr.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: read-on-let-array-ok -->
Reading from a `let` array (non-mutating methods) should work fine.

```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	let arr = IntArray.create(0)
	let n = arr.count()
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: push-on-var-array-ok -->
Calling `push` on a `var` array should work fine.

```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(42)
	let x = arr.get(0)
	return try x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: read-on-var-self-field-array-ok -->
A bare self-field name used as a method receiver loads the field, not the receiver: `items.count()` answers the count of the array the field holds, `1` after one push.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: push-on-var-self-field-array-ok -->
A `var` field's container may be written through its bare self-field name in a method taken `mutates self`. The field's own `var` is what decides, and not the receiver binding.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self, v Integer)
		items.push(v)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: append-on-var-self-field-string-ok -->
The `String` half of the same rule.

```maxon
typealias Integer = int(i64.min to i64.max)

type Buf
	export var s as String

	static function create() returns Buf
		return Self{s: "ab"}
	end 'create'

	function grow(mutates self)
		s = "{s}XY"
	end 'grow'

	function size() returns Integer
		return s.byteLength()
	end 'size'
end 'Buf'

function main() returns ExitCode
	var b = Buf.create()
	b.grow()
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: push-on-let-self-field-array-ok -->
The same program through `b.add(1)`: the array a `var` field holds is pushed onto, and the count is `1`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self, v Integer)
		items.push(v)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.push-through-a-field-chain-off-a-static-let -->
A `static let` is no variable, so a chain through it is refused as the receiver of a writing method: `Facts.shared.counts` is a chain, and the push would write the constant, so it is refused (E2013) rather than written.

```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

type Facts
	export var counts as CountArray
	static let shared = Facts{counts: CountArray from [0]}
end 'Facts'

function main() returns ExitCode
	Facts.shared.counts.push(1)
	return try Facts.shared.counts.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:15: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: push-through-a-field-chain-off-a-local-let-ok -->
The same chain off a local `let` writes the record the field holds, as off a `var`
(`push-through-a-field-chain-off-a-local-var-ok`). A `self`-rooted chain is a parameter's, so `self.items.push(v)`
inside the type's own method is legal on any receiver.

```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

type Facts
	export var counts = CountArray.create(0)

	static function create() returns Facts
		return Self{}
	end 'create'
end 'Facts'

function main() returns ExitCode
	var facts = Facts.create()
	facts.counts.push(1)
	return try facts.counts.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: push-through-a-field-chain-off-a-local-var-ok -->
The same chain off a `var` writes the record the field holds.

```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

type Facts
	export var counts = CountArray.create(0)

	static function create() returns Facts
		return Self{}
	end 'create'
end 'Facts'

function main() returns ExitCode
	var facts = Facts.create()
	facts.counts.push(1)
	return try facts.counts.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.a-container-cannot-be-returned-from-a-borrowed-parameter -->
### Returning the Array a Call Was Handed

`pass` hands back the array it borrows, which would make its result the record `a` names, so the return is a move out of a borrow and is refused (`E3900`), and the push on the result, which is no variable, is refused as well (`E2013`).

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function pass(s IntArray) returns IntArray
	return s
end 'pass'

function main() returns ExitCode
	let a = IntArray.create(0)
	pass(a).push(9)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:7:9: 's' is borrowed, not owned, so it cannot be moved into the return value; use 's.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:12:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: error.a-push-through-a-returned-container-is-refused -->
### Writing an Array Through a Call That Returns It

The result of `pass(a)` is a value of its own, not a variable, so a push has nothing to write and is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function pass(s IntArray) returns IntArray
	return s.clone()
end 'pass'

function main() returns ExitCode
	let a = IntArray.create(0)
	pass(a).push(9)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: append-to-a-string-field-off-a-local-let -->
A `String` field of a `let` holder is storage of the `let`'s record, so appending to it writes the record.


```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create("ab")
	h.name = "{h.name}XY"
	print("{h.name}\n")
	return 0
end 'main'
```
```stdout
abXY
```
```exitcode
0
```

<!-- test: error.assigning-a-string-field-off-a-static-let-is-refused -->
A `String` is written by assigning an interpolation to it, and the field of a `static let` is not a variable's field: the assignment is refused, since it would change nothing the program keeps.
```maxon
type Holder
	export var name as String
	static let shared = Holder{name: "ab"}
end 'Holder'

function main() returns ExitCode
	Holder.shared.name = "{Holder.shared.name}XY"
	print("{Holder.shared.name}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:8:2: the field 'name' belongs to a temporary value, so assigning it changes nothing; assign it on a variable
```
