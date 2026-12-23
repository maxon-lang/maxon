---
feature: deep-let-read-only-call-results
status: experimental
keywords: [let, frozen, call result, let field, module let, keeper]
category: memory
---

# Read-only values handed back by a call

## Documentation

A function that returns a value read out of a `let` field hands the caller a copy of it, which a `let` field of another
record keeps whether or not its owner's `var` fields are written. A function that returns a `frozen with` element of an
array returns a value nothing can write, and an array of owned elements keeps a `thaw` of it. A writable value pushed into
an array of frozen elements, or handed to a parameter that takes frozen data, is refused (E3005), and a result that joins fresh data with a frozen parameter has two types, so
the `otherwise` value that joins them is refused (E3059).

## Tests

<!-- test: a-let-field-read-through-a-method-is-kept-by-a-let-field -->
`fixedName` returns the `let` field `fixed`, so the label keeps the same record although `table` is a `var` its owner still writes.

```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var visits as Integer
	let fixed as ByteArray

	static function create() returns Self
		return Self{visits: 0, fixed: "beta".toByteArray()}
	end 'create'

	function touch(mutates self)
		self.visits = try self.visits + 1 otherwise panic("out of range")
	end 'touch'

	function fixedName() returns ByteArray
		return self.fixed.clone()
	end 'fixedName'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.touch()
	let label = Label.create(table.fixedName())
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-immutable-element-read-through-a-method-is-kept-by-a-let-field -->
`nameOf` returns an element of a `immutable` array, which nothing can write. A `let` field keeps the read-only
element itself, and the record that holds it is read-only too.

```maxon
typealias Names = Array with ByteArray

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var names as Names

	static function create() returns Self
		var names = Names.create(0)
		names.push(b"alpha")
		return Self{names: names}
	end 'create'

	function register(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
	end 'register'

	function nameOf(index ElementIndex) returns frozen with ByteArray
		return freeze(try self.names.get(index).clone() otherwise panic("nameOf: no such name"))
	end 'nameOf'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register(freeze(b"gamma"))
	let label = Label.create(table.nameOf(1))
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-immutable-element-read-through-a-method-is-kept-by-a-let-field-as-a-clone -->
The same program keeping a clone of the element: the `let` field holds data of its own.

```maxon
typealias Names = Array with ByteArray

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var names as Names

	static function create() returns Self
		var names = Names.create(0)
		names.push(b"alpha")
		return Self{names: names}
	end 'create'

	function register(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
	end 'register'

	function nameOf(index ElementIndex) returns frozen with ByteArray
		return freeze(try self.names.get(index).clone() otherwise panic("nameOf: no such name"))
	end 'nameOf'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register(freeze(b"gamma"))
	let label = Label.create(table.nameOf(1).clone())
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-immutable-element-read-through-a-method-is-pushed-into-a-immutable-container -->
The same result is stored into another `immutable` container.

```maxon
typealias Names = Array with ByteArray

type Table
	var names as Names

	static function create() returns Self
		var names = Names.create(0)
		names.push(b"alpha")
		return Self{names: names}
	end 'create'

	function register(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
	end 'register'

	function nameOf(index ElementIndex) returns frozen with ByteArray
		return freeze(try self.names.get(index).clone() otherwise panic("nameOf: no such name"))
	end 'nameOf'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register(freeze(b"gamma"))
	var roster = Names.create(0)
	roster.push(thaw(table.nameOf(1)))
	return try roster.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.a-writable-element-read-through-a-method-is-refused-by-a-container-of-frozen-elements -->
The twin of the case above with elements that are not frozen: `Table.nameOf` hands back a writable element, so pushing the result into an array of frozen elements is refused until it is frozen.
```maxon
typealias Names = Array with ByteArray

typealias Roster = Array with frozen with ByteArray

type Table
	var names as Names

	static function create() returns Self
		var names = Names.create(0)
		names.push("alpha".toByteArray())
		return Self{names: names}
	end 'create'

	function register(mutates self, consumes name ByteArray)
		self.names.push(name)
	end 'register'

	function nameOf(index ElementIndex) returns ByteArray
		return (try self.names.get(index) otherwise panic("nameOf: no such name")).clone()
	end 'nameOf'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register("gamma".toByteArray())
	var roster = Roster.create(0)
	roster.push(table.nameOf(1))
	return try roster.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3005: specs/deep-let-read-only-call-results/error.a-writable-element-read-through-a-method-is-refused-by-a-container-of-frozen-elements.maxon:28:9: argument type mismatch for 'value': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: a-module-let-returned-by-a-function-is-kept-by-a-let-field -->
`banner` returns a module-level `let`, which is `immutable`, so its result and the label's `let` field are declared `immutable`.

```maxon
let Banner = b"banner"

type Label
	export let text as frozen with ByteArray

	static function create(text frozen with ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

function banner() returns frozen with ByteArray
	return freeze(Banner)
end 'banner'

function main() returns ExitCode
	let label = Label.create(banner())
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-merge-of-a-let-field-and-a-fresh-value-is-kept-by-a-let-field -->
`pick` returns the `let` field on one path and a fresh array on the other. Neither has another writer, so the
`let` field of the label keeps either.

```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var visits as Integer
	let fixed as ByteArray

	static function create() returns Self
		return Self{visits: 0, fixed: "beta".toByteArray()}
	end 'create'

	function touch(mutates self)
		self.visits = try self.visits + 1 otherwise panic("out of range")
	end 'touch'

	function pick(useFixed bool) returns ByteArray
		if useFixed 'fixed'
			return self.fixed.clone()
		end 'fixed'
		return ByteArray.create(0)
	end 'pick'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.touch()
	let label = Label.create(table.pick(true))
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-var-fields-element-returned-by-a-method-is-kept-by-a-let-field -->
`nameOf` returns an element of a plain array its `var` field holds, which `table` may still write, and the `let` field of the label keeps it.

```maxon
typealias NameList = Array with ByteArray

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var names as NameList

	static function create() returns Self
		var names = NameList.create(0)
		names.push("alpha".toByteArray())
		return Self{names: names}
	end 'create'

	function register(mutates self, name ByteArray)
		self.names.push(name.clone())
	end 'register'

	function nameOf(index ElementIndex) returns ByteArray
		return try self.names.get(index).clone() otherwise panic("nameOf: no such name")
	end 'nameOf'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register("gamma".toByteArray())
	let label = Label.create(table.nameOf(1))
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-merge-of-a-let-field-and-a-var-fields-element-is-kept-by-a-let-field -->
`pick` returns the `let` field on one path and an element of the plain array a `var` field holds on the other; the `let` field of the label keeps either.

```maxon
typealias NameList = Array with ByteArray

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Table
	var names as NameList
	let fixed as ByteArray

	static function create() returns Self
		var names = NameList.create(0)
		names.push("alpha".toByteArray())
		return Self{names: names, fixed: "beta".toByteArray()}
	end 'create'

	function register(mutates self, name ByteArray)
		self.names.push(name.clone())
	end 'register'

	function pick(useFixed bool) returns ByteArray
		if useFixed 'fixed'
			return self.fixed.clone()
		end 'fixed'
		return try self.names.get(0).clone() otherwise panic("pick: no names")
	end 'pick'
end 'Table'

function main() returns ExitCode
	var table = Table.create()
	table.register("gamma".toByteArray())
	let label = Label.create(table.pick(true))
	return try label.text.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.a-writable-value-is-refused-where-a-lookup-or-the-argument-takes-frozen-data -->
`spell` returns a lookup on one path and its own parameter on the other, and the table holds frozen names, so the join is
frozen with frozen. The same `spell` handed a writable `var` that is read again is refused by type: the parameter takes frozen
data, and `scratch` is still writable.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias RenameMap = Map with (ByteArray, frozen with ByteArray)

type Labelled
	export let label as frozen with ByteArray

	static function create(consumes label frozen with ByteArray) returns Self
		return Self{label: label}
	end 'create'

	function size() returns Integer
		return self.label.count() as Integer
	end 'size'
end 'Labelled'

type Names
	var renames as RenameMap

	static function create() returns Self
		return Self{renames: RenameMap.create()}
	end 'create'

	function spell(name frozen with ByteArray) returns frozen with ByteArray
		return (try self.renames.get(name) otherwise name).clone()
	end 'spell'
end 'Names'

function main() returns ExitCode
	let names = Names.create()
	var scratch = ByteArray.create(0)
	scratch.push(1)
	let labelled = Labelled.create(names.spell(scratch))
	return try (labelled.size() + scratch.count() as Integer) as ExitCode otherwise panic("a small size")
end 'main'
```
```maxoncstderr
error E3005: specs/deep-let-read-only-call-results/error.a-writable-value-is-refused-where-a-lookup-or-the-argument-takes-frozen-data.maxon:34:39: argument type mismatch for 'name': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: error.a-lookup-or-the-argument-joins-fresh-and-frozen-data -->
`spell` returns a lookup on one path and its own parameter on the other. The lookup is fresh data and the parameter is
frozen, and frozen and fresh data are different types, so the `otherwise` value that joins them is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias RenameMap = Map with (ByteArray, ByteArray)

typealias Roster = Array with (frozen with ByteArray)

type Labelled
	export let label as frozen with ByteArray

	static function create(consumes label frozen with ByteArray) returns Self
		return Self{label: label}
	end 'create'

	function size() returns Integer
		return self.label.count() as Integer
	end 'size'
end 'Labelled'

type Names
	var renames as RenameMap

	static function create() returns Self
		return Self{renames: RenameMap.create()}
	end 'create'

	function spell(name frozen with ByteArray) returns frozen with ByteArray
		return try self.renames.get(name) otherwise name
	end 'spell'
end 'Names'

function main() returns ExitCode
	let names = Names.create()
	var roster = Roster.create(0)
	roster.push(freeze(b"first"))
	let labelled = Labelled.create(names.spell(try roster.get(0) otherwise panic("the roster holds one name")))
	return try labelled.size() as ExitCode otherwise panic("a small size")
end 'main'
```
```maxoncstderr
error E3059: <fragment>:28:10: type mismatch: 'otherwise type 'frozen with (Array with Byte)' does not match expected type 'Array with Byte''
```
