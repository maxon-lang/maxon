---
feature: handle-holder-arrays
status: stable
keywords: [array, handle, pin, destructor, wasm32-wasi]
category: memory
---
# Arrays Of Handle Holders Drop On Every Lane

## Documentation

An array of structs that hold a `__ManagedHandle` drops each element through the handle's destructor. An array of structs that hold a `__ManagedPin`, which has no drop, cannot be left to the end of its scope.

## Tests

<!-- test: an-array-of-process-handle-holders-is-dropped-on-every-lane -->
<!-- tier: stdlib -->
A lane with no process-sampling substrate cannot open a `__ManagedHandle`, so an array of structs holding one is empty there and its drop closes nothing.

```maxon
type Holder
	export var h as __ManagedHandle

	static function create(consumes h __ManagedHandle) returns Self
		return Self{h: h}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function main() returns ExitCode
	let a = Holders.create(0)
	print("{a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: an-array-of-machine-pin-holders-left-to-the-end-of-its-scope-is-refused -->
<!-- tier: stdlib -->
A `__ManagedPin` is ended only by calling one of its destructors, so a struct holding one is no `Droppable` value, and an array of such structs left to the end of its scope is refused (`E3919`) on every lane.

```maxon
type Holder
	export var p as __ManagedPin

	static function create(consumes p __ManagedPin) returns Self
		return Self{p: p}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function main() returns ExitCode
	let a = Holders.create(0)
	print("{a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/handle-holder-arrays/an-array-of-machine-pin-holders-left-to-the-end-of-its-scope-is-refused.maxon:15:2: 'a' still holds its value at this 'return', which drops it, but 'Array with Holder' cannot be dropped ('Array with Holder' holds 'Holder' as its elements; 'Holder' holds '__ManagedPin' in its field 'p'; '__ManagedPin' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```
