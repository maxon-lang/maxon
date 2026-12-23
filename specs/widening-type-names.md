---
feature: widening-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Widening type names

## Documentation

A binding to the local `Count` cannot satisfy a request for the library’s `Count`.

## Tests

<!-- test: error.widening-type-names -->
```maxon
typealias Count = int(0 to 9)

interface Source uses Item
	function get() returns Item
end 'Source'

type Counter implements Source with Count
	function get() returns Count
		return 0
	end 'get'
end 'Counter'

function widen(value Counter) returns Source with stdlib.Count
	return value
end 'widen'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3127: <fragment>:15:2: cannot widen 'Counter' to the existential type 'Source' with its associated type 'Item' bound to 'stdlib.Count' — 'Counter' binds 'Item' to 'Count'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Item' to 'stdlib.Count'
```
