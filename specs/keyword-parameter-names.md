---
feature: keyword-parameter-names
status: stable
keywords: [parser, parameter, keyword, type, enum, union, interface]
category: parser-edge-cases
---

# Keyword Parameter Names

## Documentation

Reserved keywords such as `type`, `enum`, `union`, and `interface` may be
used as function parameter names. Parameter lists are always enclosed in
parentheses, so they cannot be confused with top-level type declarations.

The compiler's cross-file name pre-scanner tracks parenthesis nesting, so
a parameter pair like `type StdType` inside a function signature is not
read as a top-level `type StdType` declaration — a phantom non-exported
type that would shadow the real `StdType` across every other file in the
project. These tests pin that using `type`/`enum`/`union`/`interface`
as a parameter name does not shadow a real exported type declared in a
different file.

`array` and `of` are a different claim, and the last case below is its
home: they are not keywords at all. They are ordinary
identifiers, usable as a parameter name, an argument label and a local
binding like any other word.

## Tests

<!-- test: type-as-parameter-name-crossfile -->
```maxon
// --- file: api/shared.maxon
export typealias StdType = int(i64.min to i64.max)

// --- file: api/helper.maxon
export function identity(type StdType) returns StdType
	return type
end 'identity'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.identity(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: enum-as-parameter-name-crossfile -->
```maxon
// --- file: api/shared.maxon
export typealias StdType = int(i64.min to i64.max)

// --- file: api/helper.maxon
export function pickOne(enum StdType) returns StdType
	return enum
end 'pickOne'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.pickOne(7) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: union-as-parameter-name-crossfile -->
```maxon
// --- file: api/shared.maxon
export typealias StdType = int(i64.min to i64.max)

// --- file: api/helper.maxon
export function asis(union StdType) returns StdType
	return union
end 'asis'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.asis(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: interface-as-parameter-name-crossfile -->
```maxon
// --- file: api/shared.maxon
export typealias StdType = int(i64.min to i64.max)

// --- file: api/helper.maxon
export function passthrough(interface StdType) returns StdType
	return interface
end 'passthrough'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.passthrough(5) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: array-and-of-are-ordinary-identifiers -->
Neither word is reserved: `array` and `of` each name a parameter AND a
local binding here, and `of` is an argument label besides. The exit code is
the product of all four bindings, so a program that merely PARSED could not
produce it.
```maxon
typealias StdType = int(i64.min to i64.max)

function repeated(array StdType, of StdType) returns StdType
	return try array * of otherwise panic("out of range")
end 'repeated'

function main() returns ExitCode
	let array = 6
	let of = 7
	return try repeated(array, of: of) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-lazy-parameter-is-named-by-a-keyword -->
`lazy` stands before a parameter's name, whatever that name is: `from`, `to` and every other keyword that names a
parameter.

```maxon
typealias Count = int(0 to 100)

function sum(use bool, lazy from Count, lazy to Count, lazy type Count) returns Count
	if use 'used'
		return try from + to + type otherwise panic("out of range")
	end 'used'
	return 0
end 'sum'

function main() returns ExitCode
	return sum(true, from: 30, to: 10, type: 2) as ExitCode
end 'main'
```
```exitcode
42
```
