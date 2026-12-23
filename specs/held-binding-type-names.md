---
feature: held-binding-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Held binding type names

## Documentation

The concrete `Cursor` that `Bag` returns lacks the `current` method of the interface `api.Cursor`.

## Tests

<!-- test: error.held-binding-type-names -->
```maxon
// --- file: api/api.maxon
export interface Cursor
	function current() returns Count
end 'Cursor'

// --- file: app/main.maxon
type Cursor
end 'Cursor'

interface Source uses Item
	function get() returns Item
end 'Source'

type Bag implements Source with Cursor
	function get() returns Cursor
		panic("unreachable")
	end 'get'
end 'Bag'

function widen(value Bag) returns Source with api.Cursor
	return value
end 'widen'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3126: app/<fragment>:22:2: 'Bag' binds 'Source's associated type 'Item' to 'app.Cursor', and the 'Source with api.Cursor' it is put in here holds 'Item' at the interface type 'api.Cursor' — a value widened to it has each value of a held associated type put in a value of that interface, so the binding must implement it, and 'app.Cursor' does not implement 'api.Cursor'. Declare the conformance, or hold 'Item' at an interface that 'app.Cursor' implements
```
