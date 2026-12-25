---
feature: regions-receiver-order
status: experimental
keywords: [evaluation order, receiver, assignment, argument, method call, E3186]
category: semantics
---

# A call or an assignment does not change the path it is resolved through

## Documentation

A method call holds its receiver path (`self.current.bump(...)`) while its arguments run, so an argument that changes
the object that path names is refused (E3186). An assignment holds its target path while its value is computed, and is
refused the same way when the value changes the object the path names. The fix in both is to compute the argument or the
value into a variable first.

## Tests

<!-- test: a-method-whose-argument-replaces-its-receiver-field-is-refused -->
`self.current.bump(self.advance())`: the call holds `self.current` while `advance`, which replaces `current`, runs, so the call is refused; the argument is computed into a variable first.
```maxon
typealias Tally = int(0 to u64.max)

type Stage
	export var total = 0 as Tally
	export var generation = 0 as Tally

	static function create(generation Tally) returns Self
		return Self{generation: generation}
	end 'create'

	function bump(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'bump'
end 'Stage'

type Pipeline
	var current as Stage

	static function create() returns Self
		return Self{current: Stage.create(0)}
	end 'create'

	function advance(mutates self) returns Tally
		self.current = Stage.create(try self.current.generation + 1 otherwise panic("out of range"))
		return 1
	end 'advance'

	function step(mutates self) returns String
		self.current.bump(self.advance())
		return "{self.current.generation} {self.current.total}"
	end 'step'
end 'Pipeline'

function main() returns ExitCode
	var pipeline = Pipeline.create()
	print("{pipeline.step()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-receiver-order/a-method-whose-argument-replaces-its-receiver-field-is-refused.maxon:30:21: 'self' is borrowed by the argument 'self.current', which the enclosing call holds while this runs; compute this first into a variable
```

<!-- test: an-assignment-whose-value-replaces-its-target-field-is-refused -->
`self.current.total = self.advance()`: the target is held while `advance`, which replaces `current`, computes the value, so the assignment is refused; the value is computed into a variable first.
```maxon
typealias Tally = int(0 to u64.max)

type Stage
	export var total = 0 as Tally
	export var generation = 0 as Tally

	static function create(generation Tally) returns Self
		return Self{generation: generation}
	end 'create'

	function bump(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'bump'
end 'Stage'

type Pipeline
	var current as Stage

	static function create() returns Self
		return Self{current: Stage.create(0)}
	end 'create'

	function advance(mutates self) returns Tally
		self.current = Stage.create(try self.current.generation + 1 otherwise panic("out of range"))
		return 1
	end 'advance'

	function step(mutates self) returns String
		self.current.total = self.advance()
		return "{self.current.generation} {self.current.total}"
	end 'step'
end 'Pipeline'

function main() returns ExitCode
	var pipeline = Pipeline.create()
	print("{pipeline.step()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:30:24: 'self.current.total' is the target of an assignment whose value is still being computed, and this changes it; compute the value into a variable first
```

<!-- test: a-local-receiver-rewritten-by-its-own-argument-is-refused -->
`label.equals(rewrite(label))`: `rewrite` replaces `label` through its by-reference parameter, and the receiver, a local the call reads before its arguments, would be held across the write.

```maxon
function rewrite(mutates text String) returns String
	text = "replaced"
	return "replaced"
end 'rewrite'

function main() returns ExitCode
	var label = "original"
	let same = label.equals(rewrite(label))
	print("{same}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-receiver-order/a-local-receiver-rewritten-by-its-own-argument-is-refused.maxon:9:34: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```
