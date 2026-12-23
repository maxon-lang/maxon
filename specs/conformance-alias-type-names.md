---
feature: conformance-alias-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Conformance alias type names

## Documentation

Two extensions give `Thing` a `Pair` alias. Each module declares its own `Source` interface and binds its item to its own `Value`.

## Tests

<!-- test: error.conformance-alias-type-names -->
```maxon
// --- file: things/item.maxon
export type Thing
end 'Thing'

// --- file: lefts/left.maxon
export typealias Value = int(0 to 9)

export interface Source uses Item
	function get() returns Item
end 'Source'

extension things.Thing implements Source with Value
	export function get() returns Value
		return 0
	end 'get'
end 'Thing'

extension Source
	export typealias Pair = (Item, Item)
end 'Source'

// --- file: rights/right.maxon
export typealias Value = int(0 to 12)

export interface Source uses Item
	function get() returns Item
end 'Source'

extension things.Thing implements Source with Value
	export function get() returns Value
		return 1
	end 'get'
end 'Thing'

extension Source
	export typealias Pair = (Item, Item)
end 'Source'

// --- file: app/main.maxon
function main() returns ExitCode
	let a = 0 as lefts.Value
	let b = 0 as rights.Value
	var pair as things.Thing.Pair
	return 0
end 'main'
```
```maxoncstderr
error E3941: app/<fragment>:44:14: 'Thing' implements 'lefts.Source' and 'rights.Source' at two bindings where module app sees it: as 'lefts.Source with lefts.Value' by an extension in module lefts and as 'rights.Source with rights.Value' by an extension in module rights, and the use of 'Pair' names neither, and no order of modules chooses between them: write the type itself, '(lefts.Value, lefts.Value)' or '(rights.Value, rights.Value)': a typealias of an extension of an interface has no spelling that names one binding
```

Both `Side` bounds extend `source.Root`. Each module supplies its own implementation of `code`.

<!-- test: error.names-both-types-extending-one-interface -->
```maxon
// --- file: source/source.maxon
export interface Root
	function code() returns Count
end 'Root'

export type Item
	export static function create() returns Self
		return Self{}
	end 'create'
end 'Item'

// --- file: lefts/side.maxon
export interface Side extends source.Root
end 'Side'

extension source.Item implements Side
	export function code() returns Count
		return 0
	end 'code'
end 'Item'

// --- file: rights/side.maxon
export interface Side extends source.Root
end 'Side'

extension source.Item implements Side
	export function code() returns Count
		return 1
	end 'code'
end 'Item'

// --- file: app/main.maxon
function checkBoth(value T) uses T returns Count where T implements lefts.Side and rights.Side
	return 0
end 'checkBoth'

function main() returns ExitCode
	_ = checkBoth(source.Item.create())
	return 0
end 'main'
```
```maxoncstderr
error E3941: app/<fragment>:39:6: 'Item' meets the bounds lefts.Side and rights.Side of 'T' in 'checkBoth' by conformances of two modules, module lefts and module rights, and both bounds extend one interface, whose methods each of them gives: declare both conformances in one module
```
