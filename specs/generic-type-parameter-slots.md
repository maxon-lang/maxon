---
feature: generic-type-parameter-slots
status: stable
keywords: [generics, type-parameter, function-value, dictionary, layout-descriptor]
category: type-system
---

# What may occupy a generic type parameter's slot

## Documentation

The concrete type a generic type's parameter is instantiated with decides what may stand in its place, so the question
"may this value stand here?" is answered against that argument, never against the parameter's name.

A function value may stand where the argument is a function `typealias`, and may not where the argument is anything else,
whatever the generic body does with it.

## Tests

### A function value binds a type parameter whose argument is a function alias

<!-- test: generic-type-parameter-slots.function-value-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

type Holder uses Element
	typealias EArray = Array with Element
	var items = EArray.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	function add(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'add'

	function first() returns Element throws ArrayError where Element implements Copyable
		return try items.get(0).clone()
	end 'first'
end 'Holder'

typealias FHolder = Holder with UnaryOp

function main() returns ExitCode
	var h = FHolder.create()
	h.add(double)
	let f = try h.first() otherwise panic("Holder.first: one element was added")
	return try f(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### Error: and it does NOT bind one whose argument is an int

The refusal names the argument the instantiation chose, `Integer`, not the type parameter.

<!-- test: generic-type-parameter-slots.error.function-value-into-an-int-argument -->
```maxon
typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

type Holder uses Element
	typealias EArray = Array with Element
	var items = EArray.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	function add(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'add'

	function first() returns Element throws ArrayError where Element implements Copyable
		return try items.get(0).clone()
	end 'first'
end 'Holder'

typealias IHolder = Holder with Integer

function main() returns ExitCode
	var h = IHolder.create()
	h.add(double)
	return try h.first() otherwise 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-type-parameter-slots/generic-type-parameter-slots.error.function-value-into-an-int-argument.maxon:29:4: cannot pass a value of type 'function' as argument 'item', which holds 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```
