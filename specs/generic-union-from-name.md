---
feature: generic-union-from-name
status: experimental
keywords: [union, fromName, inference, Droppable]
category: generics
---

# Inferring a union instance from a case name

## Documentation

A lookup of a case without a payload can take its union instance from the expected result type.
A bound on a type parameter leaves the argument to be inferred.

## Tests

<!-- test: error.literal-without-bound-without-context -->
```maxon
union Choice uses T
	some(v T)
	empty
end 'Choice'

function main() returns ExitCode
	let m = try Choice.fromName("empty") otherwise return 9
	return match m 'kind'
		empty gives 0
		some gives 1
	end 'kind'
end 'main'
```
```maxoncstderr
error E3179: specs/generic-union-from-name/error.literal-without-bound-without-context.maxon:8:21: the type argument 'T' of 'Choice.fromName' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: error.dynamic-without-bound-without-context -->
```maxon
union Choice uses T
	some(v T)
	empty
end 'Choice'

function main() returns ExitCode
	let name = "empty"
	let m = try Choice.fromName(name) otherwise return 9
	return match m 'kind'
		empty gives 0
		some gives 1
	end 'kind'
end 'main'
```
```maxoncstderr
error E3179: specs/generic-union-from-name/error.dynamic-without-bound-without-context.maxon:9:21: the type argument 'T' of 'Choice.fromName' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: result-context-without-bound -->
```maxon
union Choice uses T
	some(v T)
	empty
end 'Choice'

typealias TextChoice = Choice with String

type Box
	let item as Choice with String

	static function create() returns Self
		return Self{item: try Choice.fromName("empty") otherwise panic("field")}
	end 'create'
end 'Box'

function make(name String) returns Choice with String
	return try Choice.fromName(name) otherwise panic("return")
end 'make'

function isEmpty(m Choice with String) returns bool
	return match m 'kind'
		empty gives true
		some gives false
	end 'kind'
end 'isEmpty'

function main() returns ExitCode
	let name = "empty"
	let annotated = try Choice.fromName("empty") as Choice with String otherwise return 1
	if not isEmpty(annotated) then return 2
	if not isEmpty(try Choice.fromName(name) otherwise return 3) then return 4
	let box = Box.create()
	if not isEmpty(box.item) then return 5
	if not isEmpty(make(name)) then return 6
	let named = try TextChoice.fromName(name) otherwise return 7
	if not isEmpty(named) then return 8
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.literal-with-bound-without-context -->
```maxon
union Choice uses T where T implements Droppable
	some(v T)
	empty
end 'Choice'

function main() returns ExitCode
	let m = try Choice.fromName("empty") otherwise return 9
	return match m 'kind'
		empty gives 0
		some gives 1
	end 'kind'
end 'main'
```
```maxoncstderr
error E3179: specs/generic-union-from-name/error.literal-with-bound-without-context.maxon:8:21: the type argument 'T' of 'Choice.fromName' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: error.dynamic-with-bound-without-context -->
```maxon
union Choice uses T where T implements Droppable
	some(v T)
	empty
end 'Choice'

function main() returns ExitCode
	let name = "empty"
	let m = try Choice.fromName(name) otherwise return 9
	return match m 'kind'
		empty gives 0
		some gives 1
	end 'kind'
end 'main'
```
```maxoncstderr
error E3179: specs/generic-union-from-name/error.dynamic-with-bound-without-context.maxon:9:21: the type argument 'T' of 'Choice.fromName' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: result-context-with-bound -->
```maxon
// --- file: model/choice.maxon
export union Choice uses T where T implements Droppable
	some(v T)
	empty
end 'Choice'

// --- file: main.maxon
typealias TextChoice = model.Choice with String

type Box
	let item as model.Choice with String

	static function create() returns Self
		return Self{item: try model.Choice.fromName("empty") otherwise panic("field")}
	end 'create'
end 'Box'

function make(name String) returns model.Choice with String
	return try model.Choice.fromName(name) otherwise panic("return")
end 'make'

function isEmpty(m model.Choice with String) returns bool
	return match m 'kind'
		empty gives true
		some gives false
	end 'kind'
end 'isEmpty'

function main() returns ExitCode
	let name = "empty"
	let annotated = try model.Choice.fromName("empty") as model.Choice with String otherwise return 1
	if not isEmpty(annotated) then return 2
	if not isEmpty(try model.Choice.fromName(name) otherwise return 3) then return 4
	let box = Box.create()
	if not isEmpty(box.item) then return 5
	if not isEmpty(make(name)) then return 6
	let named = try TextChoice.fromName(name) otherwise return 7
	if not isEmpty(named) then return 8
	return 0
end 'main'
```
```exitcode
0
```
