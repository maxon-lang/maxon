---
feature: conditional-extension-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Conditional extension type names

## Documentation

A local type called `Hashable` need not implement the interface that the array’s `hash` requires.

## Tests

<!-- test: error.conditional-extension-type-names -->
```maxon
type Hashable
end 'Hashable'

typealias Items = Array with Hashable

function main() returns ExitCode
	let items = Items.create(0)
	_ = items.hash()
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:9:12: Type 'Array' has no field named 'hash' ('hash' is available as a conditional extension where Element implements stdlib.Hashable and Equatable, but 'Hashable' does not implement 'stdlib.Hashable')
```
