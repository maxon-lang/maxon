---
feature: struct-field-load-not-hoisted
status: stable
keywords: struct, field, loop, purity, hoist, loadIndirect
category: language
---
# A Struct Field's Read Is Not Hoisted Out Of A Loop That Writes It

## Documentation

A loop that writes a field can change the value of the next read. Moving that read before the loop
would make each iteration see the field's initial value. This case checks the resulting value so
that an incorrect optimization is observable even if the program exits normally.

## Tests

<!-- test: loop-writes-a-field-it-reads -->
The accumulator IS the field, so the loop's every read of it is a load and its every write is
a store. Five iterations of `c.value = c.value + 1` from 0 give **5**. A hoisted load would
read 0 on every iteration, store 1 every time, and return **1** — a plausible number, and the
reason the exit code is the only gate that can see this.

```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(0)
	var i = 0 as Integer
	while i < 5 'loop'
		c.value = try c.value + 1 otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try c.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
