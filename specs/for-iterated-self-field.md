---
feature: for-iterated-self-field
status: experimental
keywords: [for, iteration, self, field, rebind, clear, use-after-free]
category: control-flow
---

## Documentation

# Iterating a field of the enclosing `self`

A `for … in <array>` borrows the array it walks while the body runs, so a body that changes that storage is
refused with `E3186`, where the write is written. A field of the enclosing type can be named **two** ways as a
source (`items`, `self.items`) and **four** ways as a write (`items = …`, `self.items = …`, `items.clear()`,
`self.items.clear()`), and all eight programs are refused alike, at the write:

- an **assignment** rebinds the field the loop is reading;
- a **mutating method** changes the array the loop is reading.

Any other field of `self` stays writable in the body, and the iterated field is writable again after the
loop. A body that must change the field loops over a copy, `for x in self.items.clone()`.

```text
for it in items 'scan'
    items = Labels.create()   // E3186
    print("{it}\n")
end 'scan'
```

## Tests

<!-- test: error.iterated-self-field-bare-source-bare-assign-is-refused -->
The bare source, the bare write: the loop borrows the array of the field while the body runs, so a
body that rebinds the field is refused where it writes.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in items 'scan'
			items = Labels.create(0)
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:4: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-bare-source-explicit-assign-is-refused -->
The bare source, the `self.`-spelled write — the same storage, so the same refusal.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in items 'scan'
			self.items = Labels.create(0)
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:9: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-explicit-source-bare-assign-is-refused -->
The `self.`-spelled source, the bare write: the same storage, so the same refusal.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in self.items 'scan'
			items = Labels.create(0)
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:4: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-explicit-source-explicit-assign-is-refused -->
Both halves spelled with `self.`.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in self.items 'scan'
			self.items = Labels.create(0)
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:9: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-bare-source-bare-call-is-refused -->
A mutating METHOD on the iterated field changes the array the loop borrows, so the call is refused
where it is written.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in items 'scan'
			items.clear()
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:4: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-bare-source-explicit-call-is-refused -->
The chain spelling of the same call. It reaches a different door and must reach the same refusal.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in items 'scan'
			self.items.clear()
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:9: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-explicit-source-bare-call-is-refused -->
The `self.`-spelled source with the bare call.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in self.items 'scan'
			items.clear()
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:4: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: error.iterated-self-field-explicit-source-explicit-call-is-refused -->
Both halves of the call spelled with `self.`.
```maxon
typealias Tally = int(0 to 1000)

typealias Labels = Array with String

type Bag
	export var items as Labels

	static function create() returns Self
		var a = Labels.create(0)
		a.push("first heap element {40 + 2}")
		a.push("second heap element {40 + 5}")
		return Self{items: a}
	end 'create'

	function sum(mutates self) returns Tally
		var total = 0 as Tally
		for it in self.items 'scan'
			self.items.clear()
			print("{it}\n")
			total = try total + (it.byteLength() as Tally) otherwise panic("out of range")
		end 'scan'
		return try total + (items.count() as Tally) otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:9: 'self.items' is borrowed by the enclosing loop over 'self.items', which lends its elements while the body runs; loop over a copy: 'for x in self.items.clone()', or change it after the loop
```

<!-- test: unrelated-self-field-stays-writable -->
Every OTHER field of the same `self` is writable inside the body too, and its write takes effect.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

type Bag
	export var items as IntArray
	export var seen as Int

	static function create() returns Self
		var a = IntArray.create(0)
		a.push(5)
		a.push(7)
		return Self{items: a, seen: 0}
	end 'create'

	function sum(mutates self) returns Int
		var total = 0 as Int
		for it in self.items 'scan'
			seen = try seen + 1 otherwise panic("out of range")
			total = try total + it otherwise panic("out of range")
		end 'scan'
		return try total + seen otherwise panic("out of range")
	end 'sum'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: self-field-writable-after-the-loop -->
The loop's reference to its source is released at its `end`: the field is written on the very
next line, and a reference the loop kept would leak the record (exit 101).
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

type Bag
	export var items as IntArray

	static function create() returns Self
		var a = IntArray.create(0)
		a.push(5)
		a.push(7)
		return Self{items: a}
	end 'create'

	function sumThenClear(mutates self) returns Int
		var total = 0 as Int
		for it in items 'scan'
			total = try total + it otherwise panic("out of range")
		end 'scan'
		items.clear()
		return try total + items.count() as Int otherwise panic("out of range")
	end 'sumThenClear'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return try b.sumThenClear() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```
