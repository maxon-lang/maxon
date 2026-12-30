---
feature: static-methods
status: stable
keywords: [static, methods, type, constructor]
category: types
---

# Static Methods

## Documentation

### Static Methods

Use the `static` keyword to declare a method that doesn't operate on an instance:

```text
typealias Integer = int(i64.min to i64.max)

type Counter
  var value as Integer

  static function create() returns Counter
    return Counter{value: 0}
  end 'create'

  function increment(mutates self)
    self.value = try self.value + 1 otherwise panic("out of range")
  end 'increment'
end 'Counter'

function main() returns ExitCode
  var c = Counter.create()
  c.increment()
  return 0
end 'main'
```

Static methods are commonly used for:
- Constructors that return new instances
- Factory methods with custom initialization logic
- Utility functions related to the type

## Tests

<!-- test: static-method-basic -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function make(v Integer) returns Box
		return Box{value: v}
	end 'make'
end 'Box'

function main() returns ExitCode
	let b = Box.make(42)
	return try b.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: static-method-no-self -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Math
	var unused as Integer

	static function add(a Integer, b Integer) returns Integer
		return try a + b otherwise panic("out of range")
	end 'add'
end 'Math'

function main() returns ExitCode
	return try Math.add(20, b: 22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: export-static-method -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Factory
	export var id as Integer

	static function create(val Integer) returns Factory
		return Factory{id: val}
	end 'create'

	static function zero() returns Factory
		return Factory.create(0)
	end 'zero'
end 'Factory'

function main() returns ExitCode
	let f1 = Factory.create(100)
	let f2 = Factory.zero()
	return try f1.id + f2.id otherwise panic("out of range")
end 'main'
```
```exitcode
100
```
