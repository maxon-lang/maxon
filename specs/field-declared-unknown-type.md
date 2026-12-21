---
feature: field-declared-unknown-type
status: stable
keywords: [field, type, resolution, E3011, declaration-site]
category: type-system
---

# A declaration that names an undeclared type is E3011

## Documentation

A program names a type in a parameter, a return type, a field and a tuple element. A name that no declaration gives is
`E3011`, an unknown type, reported at the type name in the declaration that writes it, even when nothing reads what it
declares: the check is on the declaration, not on a use.

A member access on a value whose declared type is such a name is refused for the declaration alone. The refusal does not
say the value is some other type, since the source does not say it: a parameter declared `NoSuchTypeAtAll` is reported as
an unknown type, whether the access is a field read, a read through a closure's capture or a method call.

A name the compiler reserves, `CharacterSet` among them, cannot be declared by a program but is not undeclared: a parameter
may name it, as the library's own `trim` does.

## Tests

<!-- test: field-unknown-type-read -->
```maxon

type Value
	export var n as Nonexistent

	static function create() returns Self
		return Value{n: 7}
	end 'create'
end 'Value'

function main() returns ExitCode
	let v = Value.create()
	return v.n
end 'main'
```
```maxoncstderr
error E3011: <fragment>:4:18: Unknown type 'Nonexistent'
```

<!-- test: field-unknown-type-unread -->
An undeclared field type is a DECLARATION error, so it is reported even when no code ever reads
the field. The walk is over the registry, not over the uses — which is what makes it a check on
the declaration rather than an accident of a load site being present.
```maxon

typealias Integer = int(i64.min to i64.max)

type Value
	export var n as Integer
	export var bad as Nonexistent

	static function create() returns Self
		return Value{n: 42, bad: 0}
	end 'create'
end 'Value'

function main() returns ExitCode
	let v = Value.create()
	return v.n
end 'main'
```
```maxoncstderr
error E3011: <fragment>:7:20: Unknown type 'Nonexistent'
```

<!-- test: param-unknown-type-member-access -->
A field access on a parameter whose declared type is undeclared is refused for the declaration: `h` is declared `NoSuchTypeAtAll` and nothing else, so the report says the type is unknown and does not call `h` some other type, which the source does not say. It is the same undeclared-name fact the two cases above report, named by the name the source wrote.
```maxon

typealias Small = int(0 to 1000)

type Holder
	export var v as Small

	static function make(n Small) returns Holder
		return Self{v: n}
	end 'make'
end 'Holder'

function takes(h NoSuchTypeAtAll) returns Small
	return h.v
end 'takes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:13:18: Unknown type 'NoSuchTypeAtAll'
```

<!-- test: param-unknown-type-captured-member-access -->
The same fact reached through a closure's capture: a field access on the captured `h` is refused for its undeclared type as the plain access is.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function outer(h NoSuchTypeAtAll) returns Integer
	return apply(function(_ Integer) gives h.v, x: 0)
end 'outer'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/field-declared-unknown-type/param-unknown-type-captured-member-access.maxon:11:18: Unknown type 'NoSuchTypeAtAll'
```

<!-- test: param-unknown-type-method-call -->
And a method call on a value of the undeclared type: the report is the unknown type again, named by the name the source wrote.
```maxon

typealias Small = int(0 to 1000)

function takes(h NoSuchTypeAtAll) returns Small
	return h.readIt()
end 'takes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:5:18: Unknown type 'NoSuchTypeAtAll'
```

<!-- test: param-unknown-type-unread -->
A parameter whose undeclared type no member access ever reaches parses, so `resolveTypes` reports it,
at the type name in the parameter's declaration.
```maxon

function take(n NoSuchTypeAtAll) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:3:17: Unknown type 'NoSuchTypeAtAll'
```

<!-- test: return-unknown-type -->
A return type naming no declared type is reported at the type name after `returns`.
```maxon

function make() returns NoSuchTypeAtAll
	return 0
end 'make'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:3:25: Unknown type 'NoSuchTypeAtAll'
```

<!-- test: tuple-element-unknown-type -->
A tuple type's element is a declaration type position too, so an unknown element type is reported at
its name inside the tuple.
```maxon

typealias Small = int(0 to 100)

function take(p (NoSuchElementType, Small)) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:5:18: Unknown type 'NoSuchElementType'
```

<!-- test: tuple-element-unknown-type-at-each-declaration -->
The same tuple type written in two declarations is reported at each one: a declaration's element
position belongs to that declaration, not to the first that spelled the tuple.
```maxon

typealias Small = int(0 to 100)

function take(p (NoSuchElementType, Small), q (NoSuchElementType, Small)) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:5:18: Unknown type 'NoSuchElementType'
error E3011: <fragment>:5:48: Unknown type 'NoSuchElementType'
```

<!-- test: tuple-alias-element-unknown-type -->
A tuple typealias is the declaration that writes the tuple, so its unknown element is reported inside the alias and not at a use of it.
```maxon

typealias Small = int(0 to 100)

typealias P = (NoSuchElementType, Small)

function take(p P) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/field-declared-unknown-type/tuple-alias-element-unknown-type.maxon:5:16: Unknown type 'NoSuchElementType'
```

<!-- test: nested-tuple-element-unknown-type -->
A tuple inside a tuple reports its own unknown element; the outer element, the inner tuple, resolves.
```maxon

typealias Small = int(0 to 100)

function take(p ((NoSuchElementType, Small), Small)) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:5:19: Unknown type 'NoSuchElementType'
```

<!-- test: tuple-element-unknown-type-in-a-field-and-a-parameter -->
The same tuple spelled by a field and by a parameter is reported at each spelling.
```maxon

typealias Small = int(0 to 100)

type Holder
	export let pair as (NoSuchElementType, Small)
end 'Holder'

function take(p (NoSuchElementType, Small)) returns ExitCode
	return 0
end 'take'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:6:22: Unknown type 'NoSuchElementType'
error E3011: <fragment>:9:18: Unknown type 'NoSuchElementType'
```

<!-- test: compiler-reserved-base-type-is-nameable-at-a-parameter -->
A name the compiler reserves is not an undeclared name, and it is not an unnameable one: `CharacterSet` cannot be declared by a program, but a parameter may name it, as the library's own `trim` does. The loop over a `String` gives each cluster as a `String`, so each is made a `Character` to ask the set.
```maxon

typealias HitCount = int(0 to u64.max)

function countIn(s String, chars CharacterSet) returns HitCount
	var seen = 0 as HitCount
	for c in s 'scan'
		if chars.contains(try Character.fromString(c) otherwise panic("not one character")) 'hit'
			seen = try seen + 1 otherwise panic("out of range")
		end 'hit'
	end 'scan'
	return seen
end 'countIn'

function main() returns ExitCode
	return try countIn("a b c", chars: CharacterSet.whitespaces) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
