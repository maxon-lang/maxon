---
status: implemented
---

# Type Checking

## Notes
Type checking ensures argument types match parameter types at compile time.

## Docs
The compiler validates that function and method arguments match the expected parameter types. Type mismatches are reported as compile-time errors (E3005).

## Tests

<!-- test: method-call-wrong-self-type -->
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = StringArray.create(0)
	arr.append("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/method-call-wrong-self-type.maxon:6:6: argument type mismatch for 'other': expected 'StringArray', got 'String'
```

<!-- test: method-call-wrong-element-type -->
<!-- positions: moved -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/method-call-wrong-element-type.maxon:7:6: argument type mismatch for 'value': expected 'Int', got 'String'
```

<!-- test: function-call-string-where-int-expected -->
```maxon

typealias Integer = int(i64.min to i64.max)

function takeInt(n Integer) returns Integer
	return n
end 'takeInt'

function main() returns ExitCode
	takeInt("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/function-call-string-where-int-expected.maxon:10:2: argument type mismatch for 'n': expected 'Integer', got 'String'
```

<!-- test: function-call-primitive-where-struct-expected -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

function takeArray(arr IntegerArray) returns Integer
	return arr.count()
end 'takeArray'

function main() returns ExitCode
	takeArray(42)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/function-call-primitive-where-struct-expected.maxon:12:2: argument type mismatch for 'arr': expected 'IntegerArray', got 'int'
```

<!-- test: function-call-wrong-struct-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer
end 'Point'

type Size
	export var w as Integer
	export var h as Integer

	static function create(w Integer, h Integer) returns Self
		return Self{w: w, h: h}
	end 'create'
end 'Size'

function takePoint(p Point) returns Integer
	return p.x
end 'takePoint'

function main() returns ExitCode
	let s = Size.create(5, h: 10)
	takePoint(s)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/function-call-wrong-struct-type.maxon:25:2: argument type mismatch for 'p': expected 'Point', got 'Size'
```

<!-- test: stdlib-function-call-wrong-type -->
```maxon
function main() returns ExitCode
	print(42)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/stdlib-function-call-wrong-type.maxon:3:2: argument type mismatch for 'value': expected 'String', got 'int'
```

<!-- test: implicit-method-call-wrong-type -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (README, Where it differs from Maxon: A syntax error is the grammar's) -->
<!-- positions: moved -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

type Container
	var items as IntArray

	function addWrong(s String)
	items.push(s)
	end 'addWrong'
end 'Container'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/implicit-method-call-wrong-type.maxon:9:8: argument type mismatch for 'value': expected 'Int', got 'String'
```

<!-- test: array-of-different-element-types -->
<!-- positions: moved -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

typealias StringArray = Array with String

function main() returns ExitCode
	var ints = IntArray.create(0)
	var strings = StringArray.create(0)
	ints.append(strings)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-checking/array-of-different-element-types.maxon:9:7: argument type mismatch for 'other': expected 'IntArray', got 'StringArray'
```

<!-- test: typealias-forward-reference -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FooArray = Array with Foo

type Foo
	let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Foo'

function main() returns ExitCode
	var arr = FooArray.create(0)
	arr.push(Foo.create(42))
	return try arr.count() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: typealias-after-usage -->
A typealias defined after the type that uses it as a field should resolve correctly.
```maxon

typealias Integer = int(i64.min to i64.max)

type Container
	export var items as ItemArray

	static function create(items ItemArray) returns Self
		return Self{items: items.clone()}
	end 'create'
end 'Container'

typealias ItemArray = Array with Item

type Item
	export let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

function main() returns ExitCode
	var c = Container.create(ItemArray.create(0))
	c.items.push(Item.create(7))
	return try c.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.circular-typealias-self-reference -->
A typealias that references itself should be a compile error.
```maxon
typealias A = Array with A

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2012: specs/type-checking/error.circular-typealias-self-reference.maxon:2:26: Circular typealias dependency: A
```

<!-- test: error.circular-typealias-mutual -->
<!-- positions: moved -->
Two typealiases that reference each other should be a compile error.
```maxon
typealias A = Array with B

typealias B = Array with A

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2012: specs/type-checking/error.circular-typealias-mutual.maxon:2:11: Circular typealias dependency: A -> B -> A
```
