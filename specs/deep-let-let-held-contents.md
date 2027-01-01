---
feature: deep-let-let-held-contents
status: experimental
keywords: [let, frozen, let field, keep, mutable container, payload-free union, module let, value type]
category: memory
---

# What a record holds through its `let` fields

## Documentation

A `let` field is a name that is never reassigned, and the record it holds is written like any other. A parameter declared
`frozen with` takes frozen data, and a parameter that is consumed and kept in a `var` field refuses a frozen argument (E3197).
A frozen value handed to a `mutates` parameter is refused by type (E3005). A record whose fields are all `let` values is a value type and goes anywhere, and so is a union whose every payload is a
`let` value.

A payload-free case of a union held in a module-level `let` has no storage to write, so it passes every door a case with a
payload is refused at, directly or through a call result.

## Tests

<!-- test: a-parameter-kept-only-in-a-let-field-of-a-pushed-record-takes-an-immutable-argument -->
`Entry` keeps `name` in a `let` field and `weight` in a `var` field. The entry goes into a mutable array, and `source.title`, itself `immutable`, is accepted as the argument for `name`, a parameter declared `immutable`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias EntryArray = Array with Entry

type Entry
	export let name as frozen with ByteArray
	export var weight as Integer

	static function create(name frozen with ByteArray) returns Self
		return Self{name: name.clone(), weight: 0}
	end 'create'
end 'Entry'

type Source
	export let title as frozen with ByteArray

	static function create() returns Self
		return Self{title: freeze(b"title")}
	end 'create'
end 'Source'

type Registry
	var entries as EntryArray

	static function create() returns Self
		return Self{entries: EntryArray.create(0)}
	end 'create'

	function add(mutates self, name frozen with ByteArray)
		self.entries.push(Entry.create(name))
	end 'add'

	function total() returns Integer
		return self.entries.count() as Integer
	end 'total'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	let source = Source.create()
	registry.add(source.title)
	return try registry.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.a-frozen-argument-is-refused-for-a-parameter-a-pushed-record-keeps-in-a-var-field -->
`name` is consumed into a `var` field here, so the pushed entry holds a writable `ByteArray`, and the frozen `source.title` is refused for it at the call.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias EntryArray = Array with Entry

type Entry
	export var name as ByteArray
	export var weight as Integer

	static function create(consumes name ByteArray) returns Self
		return Self{name: name, weight: 0}
	end 'create'
end 'Entry'

type Source
	export let title as frozen with ByteArray

	static function create() returns Self
		return Self{title: freeze(b"title")}
	end 'create'
end 'Source'

type Registry
	var entries as EntryArray

	static function create() returns Self
		return Self{entries: EntryArray.create(0)}
	end 'create'

	function add(mutates self, consumes name ByteArray)
		self.entries.push(Entry.create(name))
	end 'add'

	function total() returns Integer
		return self.entries.count() as Integer
	end 'total'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	let source = Source.create()
	registry.add(source.title)
	return try registry.total() as ExitCode otherwise panic("a small total")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:42:22: the consumes parameter 'name' of 'Registry.add' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-record-whose-fields-are-all-let-is-a-value-type-pushed-anywhere -->
`Entry` has only `let` fields of value types, so it is a value type: the entry is pushed into a mutable array and `source.size` is accepted for `id`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias EntryArray = Array with Entry

type Entry
	export let id as Integer
	export let weight as Integer

	static function create(id Integer) returns Self
		return Self{id: id, weight: 0}
	end 'create'
end 'Entry'

type Source
	export let size as Integer

	static function create() returns Self
		return Self{size: 3}
	end 'create'
end 'Source'

type Registry
	var entries as EntryArray

	static function create() returns Self
		return Self{entries: EntryArray.create(0)}
	end 'create'

	function add(mutates self, id Integer)
		self.entries.push(Entry.create(id))
	end 'add'

	function total() returns ElementIndex
		return self.entries.count()
	end 'total'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	let source = Source.create()
	registry.add(source.size)
	return try registry.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-payload-free-union-case-in-a-module-let-passes-every-door -->
`NoTarget` is a payload-free case in a module-level `let`. It is stored into a `var` field directly, through a call
result and through a merge, and none of those is refused.

```maxon
union Target
	none
	named(label String)
end 'Target'

let NoTarget = Target.none

type Walker
	var target as Target

	static function create() returns Self
		return Self{target: Target.none}
	end 'create'

	function aim(mutates self, next Target)
		self.target = next.clone()
	end 'aim'

	function aimed() returns bool
		return match self.target 'shape'
			none gives false
			named gives true
		end 'shape'
	end 'aimed'
end 'Walker'

function fallback() returns Target
	return NoTarget
end 'fallback'

function main() returns ExitCode
	var walker = Walker.create()
	walker.aim(NoTarget)
	walker.aim(fallback())
	let chosen = Target.named("x") if walker.aimed() else NoTarget
	walker.aim(chosen)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-module-let-union-case-is-not-returned-as-frozen-nor-kept-from-a-frozen-result -->
A module-level `let` holds a union case with a payload as an ordinary value, so building it is accepted. Returning it from a function declared to return a frozen value is refused at the return (E3005), and handing the frozen result of `fallback()` to a parameter that consumes it into a `var` field is refused at the call (E3197).
```maxon
union Target
	none
	named(label ByteArray)
end 'Target'

let Named = Target.named(b"x")

type Walker
	var target as Target

	static function create() returns Self
		return Self{target: Target.none}
	end 'create'

	function aim(mutates self, consumes next Target)
		self.target = next
	end 'aim'

	function aimed() returns bool
		return match self.target 'shape'
			none gives false
			named gives true
		end 'shape'
	end 'aimed'
end 'Walker'

function fallback() returns frozen with Target
	return Named
end 'fallback'

function main() returns ExitCode
	var walker = Walker.create()
	walker.aim(Named)
	walker.aim(fallback())
	let chosen = Target.none if walker.aimed() else Named
	walker.aim(chosen)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:29:2: Cannot return 'Target' from function declared to return 'frozen with Target'
error E3197: <fragment>:35:13: the consumes parameter 'next' of 'Walker.aim' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-frozen-union-is-refused-where-a-callee-changes-its-subject -->
A callee cannot write a payload through a `match` binding, which only borrows part of its subject, so it changes the subject
itself; a frozen union cannot be handed to the callee that does, because the contents of a frozen value are immutable and shared (E3197).

```maxon
union Target
	none
	named(label ByteArray)
end 'Target'

function poke(mutates t Target)
	t = Target.none
end 'poke'

function main() returns ExitCode
	var named = freeze(Target.named(ByteArray.create(0)))
	poke(named)
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/deep-let-let-held-contents/error.a-frozen-union-is-refused-where-a-callee-changes-its-subject.maxon:13:7: the mutates parameter 't' of 'poke' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: an-all-let-union-is-a-value-type-pushed-anywhere -->
Every payload of `Step` is `let`, so a `Step` is a value type exactly as an all-`let` record is: `route.first`
is pushed into a mutable array and nothing can write it.

```maxon
typealias Distance = int(0 to 100)

typealias StepArray = Array with Step

union Step
	move(distance Distance)
	stop
	wait
end 'Step'

type Route
	export let first as Step

	static function create() returns Self
		return Self{first: Step.move(3)}
	end 'create'
end 'Route'

function main() returns ExitCode
	let route = Route.create()
	var steps = StepArray.create(0)
	steps.push(route.first)
	return try steps.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-union-with-a-var-payload-is-pushed-anywhere -->
Here the payload holds a `var` field. The `let` field fixes the name `route.first` and still allows a push into a mutable array.

```maxon
typealias Distance = int(0 to 100)

typealias StepArray = Array with Step

type Move
	export var distance as Distance

	static function create(distance Distance) returns Self
		return Self{distance: distance}
	end 'create'
end 'Move'

union Step
	move(data Move)
	stop
	wait
end 'Step'

type Route
	export let first as Step

	static function create() returns Self
		return Self{first: Step.move(Move.create(3))}
	end 'create'
end 'Route'

function main() returns ExitCode
	let route = Route.create()
	var steps = StepArray.create(0)
	steps.push(route.first)
	return try steps.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
