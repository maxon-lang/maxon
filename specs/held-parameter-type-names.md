---
feature: held-parameter-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Held parameter type names

## Documentation

`Sink.take` takes a concrete `Cursor`. A caller holding any `api.Cursor` could supply a different implementation.

## Tests

<!-- test: error.held-parameter-type-names -->
```maxon
// --- file: api/api.maxon
export interface Cursor
	function current() returns Count
end 'Cursor'

// --- file: app/main.maxon
type Cursor implements api.Cursor
	function current() returns Count
		return 0
	end 'current'
end 'Cursor'

interface Sink uses Item
	function take(item Item) returns Count
end 'Sink'

type Reader implements Sink with Cursor
	function take(item Cursor) returns Count
		return item.current()
	end 'take'
end 'Reader'

function widen(value Reader) returns Sink with api.Cursor
	return value
end 'widen'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: app/<fragment>:25:2: Unsupported: 'Reader' binds 'Sink's associated type 'Item' to 'app.Cursor', and the 'Sink with api.Cursor' it is put in here holds 'Item' at the interface type 'api.Cursor', which the requirement 'take' names otherwise than as its whole result — a value of the interface passed in may hold any type that implements it, and a value inside another one or lent cannot be put in a box of its own where the table gives it. Hold 'Item' at an interface only where every requirement that names it returns it, or bind it to 'app.Cursor'
```

The loop accepts only the library's `IterationError`. The iterator factory declares a different error of that name.

<!-- test: error.names-both-types-of-iteration-error -->
```maxon
enum IterationError implements Error
	broken
end 'IterationError'

type Cursor
	function current() returns Count
		return 0
	end 'current'

	function advance(mutates self) throws stdlib.IterationError
		throw stdlib.IterationError.exhausted
	end 'advance'
end 'Cursor'

type Series
	static function create() returns Self
		return Self{}
	end 'create'

	function createIterator() returns Cursor throws IterationError
		throw IterationError.broken
	end 'createIterator'
end 'Series'

function main() returns ExitCode
	let items = Series.create()
	for item in items 'each'
		_ = item
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:28:2: Unsupported: `for … in` over a `Series`, whose `createIterator()` throws `IterationError` — the loop absorbs what the traversal protocol throws without binding it, which is sound only for the payload-free `stdlib.IterationError`; a factory throwing anything else must be called with an explicit `try` and its result iterated
```
