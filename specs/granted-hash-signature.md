---
feature: granted-hash-signature
status: experimental
keywords: [interface, diagnostics, signature]
category: type-system
---

# A granted `hash` names the library’s `HashValue`

## Documentation

The `hash` a payload-free enum declares must return the `HashValue` of `Hashable`.

## Tests

<!-- test: error.enum-hash-reports-the-two-hash-values -->
```maxon
typealias HashValue = int(0 to 9)

enum Color
	red

	function hash() returns HashValue
		return 1
	end 'hash'
end 'Color'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3130: <fragment>:7:11: `enum Color` conforms to 'Hashable' automatically — an enum without associated values is `Hashable` and `Equatable` with no `implements` clause — and its 'hash' is declared hash() returns HashValue, which does not implement hash() returns stdlib.HashValue. That member is what a `Map`/`Set` keyed by 'Color' hashes and compares through, so it must implement the requirement; rename it if it means something else
```
