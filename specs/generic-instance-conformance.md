---
feature: generic-instance-conformance
status: stable
keywords: [generics, conformance, where, constraint, instance, interface, dictionary-passing]
category: type-system
---

# A GENERIC's Instance Conforms Through Its BASE

## Documentation

Conformance in the compiler is DECLARED and the registry is keyed by the DECLARED struct name — so the
question *"does this type argument satisfy `where N is Named`"* is answered by reducing the argument
to its CONFORMER NAME and looking that name up (`ProgramSignatures.conformerTypeArgName`,
`ConformanceCheck.typeConformsTo`). A ranged alias reduces to its primitive (`Integer` → `int`); a
conforming array reduces to the one `Array` conformer.

**Without a reduction for a generic's INSTANCE**, `Wrapper with Integer` would reduce to its MANGLED
name (`Wrapper_int`) — a name no `implements` clause claims and no intrinsic row lists — and a legal
program would be refused:

```text
error E3017: Type 'IntWrapper' does not satisfy constraint 'Named' required by type parameter 'N' of 'Holder'
```

⇒ **An instance of a DECLARED generic reduces to its base**, because under dictionary-passing the
conformance is a property of the DECLARATION and its impls are ONE shared body: `Wrapper.label` is
compiled once over an opaque layout, and every instantiation dispatches into that one symbol. So one
`__witness_Wrapper.Named` table answers for all of them.

⚠ **The reduction lives on BOTH doors.** A type argument arrives
either as a resolved `genericInstance` (`Holder with (Wrapper with Integer)`) or as the NAME of a
generic-instance typealias (`Holder with IntWrapper`) — `ProgramSignatures.conformerNameOfType` and
`conformerNameOfDeclaredName`, both answering through `instanceConformerReduction`. On the instance door
alone, the nested spelling would compile while the ALIAS spelling — the one a user actually writes — would
stay E3017.

A generic declaration's own bounds still apply. `Map` requires a hashable, equatable key.
An extension can also constrain a particular conformance. For example, `Array` implements
`Hashable` and `Equatable` when its element type implements both interfaces.

For `Set`, `List` and `Map`, the compiler uses the generic declaration and the instance's
type arguments to resolve the interfaces the instance implements.

## Tests

<!-- test: instance-alias-satisfies-through-its-base -->
⭐ **THE SPELLING A USER WRITES.** `IntWrapper` names
`Wrapper with Integer`; `Wrapper` declares `implements Named`; so `Holder with IntWrapper` satisfies
`where N is Named`. The program has no stdlib in it, and it prints `wrapped`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function label() returns String
end 'Named'

type Wrapper uses T implements Named
	export var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	function label() returns String
		return "wrapped"
	end 'label'
end 'Wrapper'

type Holder uses N where N implements Named
	export var item as N

	static function create(item N) returns Self where N implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function show() returns String
		return item.label()
	end 'show'
end 'Holder'

typealias IntWrapper = Wrapper with Integer

typealias WrapHolder = Holder with IntWrapper

function main() returns ExitCode
	let h = WrapHolder.create(IntWrapper.create(5))
	print(h.show())
	return 0
end 'main'
```
```stdout
wrapped
```

<!-- test: nested-instance-spelling-satisfies-too -->
This case spells the generic instance inline at the constrained position. It must satisfy
`Named` just as the same type written through an alias does.

```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function label() returns String
end 'Named'

type Wrapper uses T implements Named
	export var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	function label() returns String
		return "wrapped"
	end 'label'
end 'Wrapper'

type Holder uses N where N implements Named
	export var item as N

	static function create(item N) returns Self where N implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function show() returns String
		return item.label()
	end 'show'
end 'Holder'

typealias IntWrapper = Wrapper with Integer

typealias WrapHolder = Holder with (Wrapper with Integer)

function main() returns ExitCode
	let h = WrapHolder.create(IntWrapper.create(5))
	print(h.show())
	return 0
end 'main'
```
```stdout
wrapped
```

<!-- test: error.a-generic-that-implements-nothing-is-still-refused -->
**THE CONTROL THAT KEEPS THE REDUCTION HONEST.** Reducing an instance to its base decides WHICH name
the conformance registry is asked about; it does not decide the answer. `Plain` is a generic that
declares no `implements`, so `Holder with PlainBox` is refused exactly as an ordinary non-conforming
struct is — and a reduction that had accepted it would have made `where` clauses unenforceable for
every generic argument in the language.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function label() returns String
end 'Named'

type Plain uses T
	export var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'
end 'Plain'

type Holder uses N where N implements Named
	export var item as N

	static function create(item N) returns Self where N implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Holder'

typealias PlainBox = Plain with Integer

typealias WrapHolder = Holder with PlainBox

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/generic-instance-conformance/error.a-generic-that-implements-nothing-is-still-refused.maxon:26:11: 'Plain with Integer' must be Named for 'N': declare 'type Plain implements Named' and add the method(s) label
```
