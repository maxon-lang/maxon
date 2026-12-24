---
feature: regions-generic-flows
status: experimental
keywords: [frozen, generic, container, type argument, store, tuple, List, Map, Array]
category: semantics
---

# Frozen and plain values in generic arguments

## Documentation

A type argument is a type: `List with Box` holds plain boxes and `List with (frozen with Box)` holds frozen ones, and the
two are different types. A frozen value is not a plain `Box`. Handing it to a position that keeps what it is given,
`List.append`, `Map.upsert`, `Array.insert`, `Slots.put`, a declared generic's own methods or any `consumes` parameter, is
`E3197`, and handing a plain value to a position of a frozen type is `E3005`; `thaw` makes an owned copy of a frozen value
and `freeze` consumes a plain one. Each store is judged by the parameter the callee declares, so a declared generic's method,
a static factory and a library method follow one rule at every instance.

Tuples are judged item by item: `(frozen with Box, Box)` and `(Box, Box)` are two types, an item of a frozen type is read
and not written, and a frozen item cannot be returned as a plain one. The same holds for list elements, map values, fields,
function results and message parameters and replies.

## Tests

<!-- test: a-frozen-value-appended-to-a-list-of-plain-boxes-is-refused -->
`BoxList` holds plain boxes, so `append` cannot take the frozen `pinned`: it would keep a frozen box in a slot that is written.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxList = List with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var list = BoxList.create()
	var pinned = freeze(Box.create(1))
	list.append(pinned)
	var first = try list.first() otherwise panic("empty")
	first.n = 9
	print("{first.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:17:14: the consumes parameter 'value' of '(List with Element).append' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-argument-to-a-function-that-upserts-it-into-a-map-of-plain-boxes-is-refused -->
`keep` stores `item` into a map of plain boxes, so it takes a plain box and the frozen `pinned` is refused at the call.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxMap = Map with (String, Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function keep(mutates into BoxMap, consumes item Box)
	into.upsert("k", value: item)
end 'keep'

function main() returns ExitCode
	var map = BoxMap.create()
	var pinned = freeze(Box.create(1))
	keep(map, item: pinned)
	print("{map.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:21:18: the consumes parameter 'item' of 'keep' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-declared-generic-method-that-stores-t-refuses-a-frozen-argument-at-a-plain-instance -->
`Stack.push` stores its `T` into the stack's own array, and `JobStack` fixes `T` to a plain `Job`, so the frozen `pinned` is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes item T)
		self.items.push(item)
	end 'push'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Stack'

typealias JobStack = Stack with Job

function main() returns ExitCode
	var mine = JobStack.create()
	var pinned = freeze(Job.create(2))
	mine.push(pinned)
	print("{mine.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:34:12: the consumes parameter 'item' of '(Stack with T).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: array-insert-of-a-frozen-value-into-an-array-of-plain-boxes-is-refused -->
`insert` is an ordinary library method with an opaque `T`, and it refuses a frozen value as `push` does.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var arr = BoxArray.create(0)
	var pinned = freeze(Box.create(1))
	arr.push(Box.create(0))
	arr.insert(0, value: pinned)
	print("{arr.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:18:23: the consumes parameter 'value' of '(Array with Element).insert' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: list-with-immutable-takes-frozen-values-and-runs -->
A frozen box is thawed into an owned copy, which a list of plain boxes takes; the element read back is that copy.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxList = List with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var list = FrozenBoxList.create()
	let pinned = freeze(Box.create(7))
	list.append(thaw(pinned))
	let first = try list.first() otherwise panic("empty")
	print("{list.count()} {first.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 7
```

<!-- test: a-declared-generic-with-an-immutable-argument-runs-beside-a-mutable-one -->
`push` stores a clone of what it is given, so one declaration takes a plain job and, in a second stack, a frozen one.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, item T) where T implements Copyable
		self.items.push(item.clone())
	end 'push'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Stack'

typealias JobStack = Stack with Job

typealias FrozenJobStack = Stack with Job

function main() returns ExitCode
	var mine = JobStack.create()
	mine.push(Job.create(1))
	var shared = FrozenJobStack.create()
	let pinned = freeze(Job.create(2))
	shared.push(pinned)
	print("{mine.size()} {shared.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: a-plain-value-pushed-into-a-declared-generic-at-a-frozen-argument-is-refused -->
`FrozenJobStack` fixes `T` to a frozen `Job`, so the plain `loose` is refused by the same method that took `pinned`.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes item T)
		self.items.push(item)
	end 'push'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Stack'

typealias FrozenJobStack = Stack with (frozen with Job)

function main() returns ExitCode
	var shared = FrozenJobStack.create()
	var loose = Job.create(2)
	shared.push(loose)
	print("{shared.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:34:9: argument type mismatch for 'item': expected 'frozen with Job', got 'Job'
```

<!-- test: a-plain-local-pushed-into-an-array-of-frozen-boxes-is-refused -->
`Array with (frozen with Box)` holds frozen boxes: a plain local cannot be stored, even though it is written afterwards.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var loose = Box.create(1)
	items.push(loose)
	loose.n = 5
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:8: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-fresh-value-pushed-into-an-array-of-frozen-boxes-is-refused -->
A fresh call result is a plain box too: the element must be frozen first.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	items.push(Box.create(1))
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:8: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-local-moved-into-an-array-of-frozen-boxes-is-refused -->
`moved` is not read again, but moving a plain box into a frozen element does not freeze it.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var moved = Box.create(1)
	items.push(moved)
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:8: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-plain-value-given-to-a-function-that-stores-its-frozen-parameter-in-an-array-is-refused -->
`stash` stores `item` into the array of frozen boxes, so its parameter is a frozen box and the call with the plain `loose` is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates items FrozenBoxes, consumes item frozen with Box)
	items.push(item)
end 'stash'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var loose = Box.create(1)
	loose.n = 5
	stash(items, item: loose)
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:2: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```

<!-- test: a-plain-value-upserted-into-a-map-of-frozen-boxes-is-refused -->
The value type of `Map with (String, frozen with Box)` is frozen, and `upsert` refuses a plain box as `push` does.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxMap = Map with (String, frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var map = FrozenBoxMap.create()
	var loose = Box.create(1)
	map.upsert("k", value: loose)
	print("{map.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:6: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-plain-value-set-into-an-array-of-frozen-boxes-is-refused -->
`set` is the indexed store, and it refuses a plain box in an array of frozen boxes as `push` does.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var pinned = freeze(Box.create(1))
	items.push(pinned)
	var loose = Box.create(2)
	try items.set(0, value: loose) otherwise ignore
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:12: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: an-array-literal-of-fresh-values-into-an-array-of-frozen-boxes-is-refused -->
The literal's elements are plain boxes, and the array it builds holds frozen ones.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes from [Box.create(1), Box.create(2)]
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:32: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-static-factory-of-a-frozen-instance-refuses-a-plain-argument -->
`FrozenHolder.wrap` has no receiver, and the alias fixes `T` to a frozen `Job`, so the plain `loose` is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	var held as T

	static function wrap(consumes item T) returns Self
		return Self{held: item}
	end 'wrap'

	function number() returns Tally
		return 1
	end 'number'
end 'Holder'

typealias FrozenHolder = Holder with (frozen with Job)

function main() returns ExitCode
	let loose = Job.create(2)
	let holder = FrozenHolder.wrap(loose)
	print("{holder.number()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:28:28: argument type mismatch for 'item': expected 'frozen with Job', got 'Job'
```

<!-- test: a-static-factory-of-a-plain-instance-refuses-a-frozen-argument -->
`PlainHolder.wrap` holds plain jobs, so the frozen `pinned` is refused there too.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	var held as T

	static function wrap(consumes item T) returns Self
		return Self{held: item}
	end 'wrap'

	function number() returns Tally
		return 1
	end 'number'
end 'Holder'

typealias PlainHolder = Holder with Job

function main() returns ExitCode
	let pinned = freeze(Job.create(2))
	let holder = PlainHolder.wrap(pinned)
	print("{holder.number()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:28:32: the consumes parameter 'item' of '(Holder with T).wrap' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-fresh-value-passed-to-a-frozen-parameter-is-refused -->
A fresh call result is a plain box: a frozen parameter takes only a frozen value, so it is written `freeze(Box.create(1))`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function take(item frozen with Box) returns Tally
	return item.n
end 'take'

function main() returns ExitCode
	let a = take(Box.create(1))
	print("{a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:10: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```

<!-- test: a-frozen-expression-is-a-receiver-and-an-argument-and-runs -->
`freeze(...)` written around a fresh expression, in parentheses where it is a receiver, gives a frozen value that a reading method and a frozen parameter take.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Box'

function take(item frozen with Box) returns Tally
	return item.n
end 'take'

function main() returns ExitCode
	let c = (freeze(Box.create(3))).peek()
	let d = take(freeze(Box.create(4)))
	print("{c} {d}\n")
	return 0
end 'main'
```
```stdout
3 4
```
```exitcode
0
```

<!-- test: a-fresh-value-given-to-a-function-that-stores-its-frozen-parameter-in-an-array-is-refused -->
The same call with a fresh box in place of the plain local: a fresh call result is a plain box too.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates items FrozenBoxes, consumes item frozen with Box)
	items.push(item)
end 'stash'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	stash(items, item: Box.create(1))
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:2: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```

<!-- test: a-plain-local-read-again-given-to-a-frozen-parameter-is-refused-once -->
The refusal is at the call; the plain local that is written again after it gets no second error.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates items FrozenBoxes, consumes item frozen with Box)
	items.push(item)
end 'stash'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var loose = Box.create(1)
	stash(items, item: loose)
	loose.n = 5
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:2: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```

<!-- test: a-frozen-crate-handed-to-a-function-that-moves-its-item-into-a-list-of-plain-boxes-is-refused -->
`load` moves the item of its `crate` into a list of plain boxes, so it takes a plain `crate` and the frozen `live` is refused at the call.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxList = List with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Crate
	export var item as Box

	static function create(consumes item Box) returns Self
		return Self{item: item}
	end 'create'
end 'Crate'

function load(consumes crate Crate, mutates into BoxList)
	let first = crate.item
	into.append(first)
end 'load'

function main() returns ExitCode
	var list = BoxList.create()
	var live = freeze(Crate.create(Box.create(1)))
	load(live, into: list)
	print("{list.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:30:7: the consumes parameter 'crate' of 'load' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-field-of-a-parameter-held-by-a-let-into-an-immutable-list-runs -->
`load` clones the item of its `crate` into the list, so a frozen `crate` is read and the list owns its own box.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxList = List with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Crate
	export var item as Box

	static function create(item Box) returns Self
		return Self{item: item.clone()}
	end 'create'
end 'Crate'

function load(crate Crate, mutates into FrozenBoxList)
	let first = crate.item.clone()
	into.append(first)
end 'load'

function main() returns ExitCode
	var list = FrozenBoxList.create()
	let live = freeze(Crate.create(Box.create(1)))
	load(live, into: list)
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-plain-item-moved-out-of-a-crate-into-a-list-of-frozen-boxes-is-refused -->
`load` moves the item of its `crate` into a list of frozen boxes, and the item is a plain box, so the append is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxList = List with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Crate
	export var item as Box

	static function create(consumes item Box) returns Self
		return Self{item: item}
	end 'create'
end 'Crate'

function load(consumes crate Crate, mutates into FrozenBoxList)
	let first = crate.item
	into.append(first)
end 'load'

function main() returns ExitCode
	var list = FrozenBoxList.create()
	var live = Crate.create(Box.create(1))
	live.item.n = 4
	load(live, into: list)
	print("{list.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:7: argument type mismatch for 'value': expected 'frozen with Box', got 'Box'
```

<!-- test: a-receiverless-generic-call-infers-the-frozen-instance-from-a-frozen-argument-and-runs -->
`Holder.wrap(pinned)` names no alias, so `T` is inferred from the argument as the frozen `Job`, and the result is a `Holder with (frozen with Job)`; a plain argument is refused at that conversion.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	var held as T

	static function wrap(consumes item T) returns Self
		return Self{held: item}
	end 'wrap'

	function number() returns Tally
		return 1
	end 'number'
end 'Holder'

typealias FrozenHolder = Holder with (frozen with Job)

function main() returns ExitCode
	let pinned = freeze(Job.create(2))
	let holder = Holder.wrap(pinned) as FrozenHolder
	print("{holder.number()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-receiverless-generic-call-with-a-mutable-argument-runs -->
The inferred instance is of the plain `Job`, and a plain argument fits it.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	var held as T

	static function wrap(item T) returns Self where T implements Copyable
		return Self{held: item.clone()}
	end 'wrap'

	function number() returns Tally
		return 1
	end 'number'
end 'Holder'

function main() returns ExitCode
	let loose = Job.create(2)
	let holder = Holder.wrap(loose)
	print("{holder.number()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-frozen-item-of-a-tuple-is-not-writable -->
The literal `(a, b)` is typed `(frozen with Box, Box)`, so `pair.1` is writable and `pair.0` is not.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var pair = (a, b)
	pair.1.n = 6
	pair.0.n = 5
	print("{pair.1.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:17:2: 'pair.0.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-tuple-parameter-with-a-frozen-item-reads-it-and-writes-the-other-item-and-runs -->
`(frozen with Box, Box)` spells the item types: `weigh` reads the first item and writes the second, and the caller sees the write in its own tuple.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function weigh(mutates pair (frozen with Box, Box)) returns Tally
	pair.1.n = try pair.1.n + 1 otherwise panic("out of range")
	return try pair.0.n + pair.1.n otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	let a = freeze(Box.create(1))
	var pair = (a, Box.create(2))
	let total = weigh(pair)
	print("{total} {pair.1.n}\n")
	return 0
end 'main'
```
```stdout
4 3
```
```exitcode
0
```

<!-- test: a-write-through-the-frozen-item-of-a-tuple-parameter-is-refused -->
A parameter spelled `(frozen with Box, Box)` reads its first item and cannot write through it.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates pair (frozen with Box, Box))
	pair.0.n = 9
end 'bump'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var pair = (a, b)
	bump(pair)
	print("{pair.1.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:13:2: 'pair.0.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-destructured-frozen-item-is-not-writable -->
Destructuring binds each name at its item's type, so `x` is frozen and `y` is writable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var (x, y) = (a, b)
	y.n = 9
	x.n = 8
	print("{y.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:17:2: 'x.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-destructured-tuple-binds-each-item-at-its-type-and-runs -->
The plain item of a destructured tuple is written and the frozen one is read.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = freeze(Box.create(1))
	let b = Box.create(2)
	var (x, y) = (a, b)
	y.n = try x.n + 8 otherwise panic("out of range")
	print("{x.n} {y.n}\n")
	return 0
end 'main'
```
```stdout
1 9
```
```exitcode
0
```

<!-- test: a-list-of-tuples-with-a-frozen-item-takes-a-matching-tuple-and-runs -->
`List with (frozen with Box, Box)` stores a tuple whose first item is frozen and reads it back with the same item types; the copy read back is written.

```maxon
typealias Tally = int(0 to u64.max)

typealias Mixed = (frozen with Box, Box)

typealias MixedList = List with Mixed

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = freeze(Box.create(1))
	let b = Box.create(2)
	var mixed = MixedList.create()
	mixed.append((a, b))
	let element = try mixed.get(0) otherwise panic("empty")
	var found = element.clone()
	found.1.n = 5
	print("{found.0.n} {found.1.n} {mixed.count()}\n")
	return 0
end 'main'
```
```stdout
1 5 1
```
```exitcode
0
```

<!-- test: a-tuple-with-a-frozen-item-into-a-list-of-plain-tuples-is-refused -->
`List with (Box, Box)` holds plain items only, so the tuple literal with a frozen first item is refused where it is stored.

```maxon
typealias Tally = int(0 to u64.max)

typealias PlainPair = (Box, Box)

typealias PlainList = List with PlainPair

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var plain = PlainList.create()
	plain.append((a, b))
	print("{plain.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:16: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-tuple-bound-to-a-local-into-a-list-of-plain-tuples-refused -->
The local `pair` is typed `(frozen with Box, Box)`; a list of `(Box, Box)` is a different type.

```maxon
typealias Tally = int(0 to u64.max)

typealias PlainPair = (Box, Box)

typealias PlainList = List with PlainPair

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var pair = (a, b)
	var plain = PlainList.create()
	plain.append(pair)
	print("{plain.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/regions-generic-flows/a-tuple-bound-to-a-local-into-a-list-of-plain-tuples-refused.maxon:21:8: argument type mismatch for 'value': expected 'PlainPair', got '(frozen with Box, Box)'
```

<!-- test: a-tuple-with-another-item-capability-is-another-type -->
`pairOf` builds a `(Box, Box)` from its frozen first item, and a frozen item is not a plain `Box`, so the tuple is refused where it is built.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function weigh(pair (Box, Box)) returns Tally
	return try pair.0.n + pair.1.n otherwise panic("out of range")
end 'weigh'

function pairOf(first frozen with Box, second Box) returns (Box, Box)
	return (first, second)
end 'pairOf'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	let both = pairOf(a, second: b)
	print("{weigh(both)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/regions-generic-flows/a-tuple-with-another-item-capability-is-another-type.maxon:17:10: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-tuple-result-type-carries-its-item-capabilities-and-runs -->
`pairOf` thaws its frozen first item and clones the second, and the plain pair it returns flows into `weigh`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function weigh(pair (Box, Box)) returns Tally
	return try pair.0.n + pair.1.n otherwise panic("out of range")
end 'weigh'

function pairOf(first frozen with Box, second Box) returns (Box, Box)
	return (thaw(first), second.clone())
end 'pairOf'

function main() returns ExitCode
	let a = freeze(Box.create(1))
	let b = Box.create(2)
	let both = pairOf(a, second: b)
	print("{weigh(both)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-nested-tuple-item-type-is-compared-and-not-writable -->
Item types nest: the first item of the inner tuple is frozen, so writing through `pair.0.0` is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var c = Box.create(3)
	var pair = ((a, b), c)
	pair.0.1.n = 7
	pair.0.0.n = 5
	print("{pair.0.1.n} {pair.1.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:18:2: 'pair.0.0.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-nested-tuple-with-another-item-capability-is-another-type -->
The inner tuple's item types are part of the outer tuple's type: `((frozen with Box, Box), Box)` is not a `((Box, Box), Box)`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function weigh(pair ((Box, Box), Box)) returns Tally
	return try pair.0.0.n + pair.0.1.n + pair.1.n otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var c = Box.create(3)
	let nested = ((a, b), c)
	print("{weigh(nested)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/regions-generic-flows/a-nested-tuple-with-another-item-capability-is-another-type.maxon:21:10: argument type mismatch for 'pair': expected '((Box, Box), Box)', got '((frozen with Box, Box), Box)'
```

<!-- test: a-tuple-of-frozen-boxes-handed-to-a-generic-method-at-a-plain-instance-is-refused -->
`absorb` stores both items of its `(T, T)` argument, and `BoxBag` fixes `T` to a plain `Box`; the tuple of frozen boxes does not fit it.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Bag uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function absorb(mutates self, consumes pair (T, T))
		self.items.push(pair.0)
		self.items.push(pair.1)
	end 'absorb'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Bag'

typealias BoxBag = Bag with Box

function main() returns ExitCode
	var bag = BoxBag.create()
	var a = freeze(Box.create(1))
	var b = freeze(Box.create(2))
	bag.absorb((a, b))
	print("{bag.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:36:14: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-tuple-of-frozen-items-handed-to-an-immutable-generic-method-runs -->
`absorb` stores clones of the items of its `(T, T)` argument, and the program hands it thawed copies of two frozen boxes.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Bag uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function absorb(mutates self, pair (T, T)) where T implements Copyable
		self.items.push(pair.0.clone())
		self.items.push(pair.1.clone())
	end 'absorb'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Bag'

typealias FrozenBag = Bag with Box

function main() returns ExitCode
	var bag = FrozenBag.create()
	let a = freeze(Box.create(1))
	let b = freeze(Box.create(2))
	bag.absorb((thaw(a), thaw(b)))
	print("{bag.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: an-immutable-element-in-a-tuple-literal-refused -->
A frozen box pushed into an array of plain boxes is refused at the push, before any tuple is built.

```maxon
typealias Tally = int(0 to u64.max)

typealias ReadOnlyBoxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = ReadOnlyBoxes.create(0)
	items.push(freeze(Box.create(1)))
	let held = try items.get(0) otherwise panic("empty")
	var b = Box.create(2)
	var pair = (held, b)
	pair.0.n = 5
	print("{pair.0.n} {b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-generic-flows/an-immutable-element-in-a-tuple-literal-refused.maxon:16:13: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-element-in-a-map-literal-stays-frozen -->
`held` is read out of an array of frozen boxes, and the map literal keeps it as a frozen value, so the write through `found` is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias ReadOnlyBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = ReadOnlyBoxes.create(0)
	items.push(freeze(Box.create(1)))
	let held = try items.get(0) otherwise panic("empty")
	var m = ["k": held.clone()]
	var found = try m.get("k") otherwise panic("missing")
	found.n = 5
	print("{found.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:20:2: 'found.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-set-literal-of-frozen-elements-runs -->
A set literal takes a thawed copy of a frozen key.

```maxon
typealias Tally = int(0 to u64.max)

typealias Keys = Set with Key

type Key implements Hashable, Equatable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function hash() returns HashValue
		return try self.n as HashValue otherwise panic("out of range")
	end 'hash'

	function equals(other Key) returns bool
		return self.n == other.n
	end 'equals'
end 'Key'

function main() returns ExitCode
	let a = freeze(Key.create(1))
	let keys = Keys from [thaw(a)]
	print("{keys.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-nested-list-of-another-element-type-is-another-type -->
`List with BoxList` and `List with FrozenBoxList` differ in the inner element type: a list of frozen boxes is not a list of plain boxes.

```maxon
typealias Tally = int(0 to u64.max)

typealias NestedBoxes = List with BoxList

typealias BoxList = List with Box

typealias FrozenBoxList = List with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var inner = FrozenBoxList.create()
	inner.append(a)
	var nested = NestedBoxes.create()
	nested.append(inner)
	print("{nested.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:23:9: argument type mismatch for 'value': expected 'BoxList', got 'FrozenBoxList'
```

<!-- test: a-frozen-value-in-a-map-literal-stays-frozen -->
A map literal of a frozen value holds frozen values, so the write through the value read back is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var m = ["k": a]
	var found = try m.get("k") otherwise panic("missing")
	found.n = 7
	print("{found.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:16:2: 'found.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-loop-variable-over-an-immutable-array-is-blamed-as-immutable -->
A frozen box pushed into an array of plain boxes is refused at the push, so no loop variable reaches it.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var pinned = freeze(Box.create(1))
	items.push(pinned)
	for item in items 'each'
		item.n = 3
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-generic-flows/a-loop-variable-over-an-immutable-array-is-blamed-as-immutable.maxon:17:13: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-write-through-a-value-read-out-of-an-immutable-list-is-blamed-as-immutable -->
A frozen box appended to a list of plain boxes is refused at the append, so no element is read out of the list.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxList = List with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let list = FrozenBoxList.create()
	let pinned = freeze(Box.create(7))
	list.append(pinned)
	let first = try list.first() otherwise panic("empty")
	first.n = 9
	print("{first.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-generic-flows/a-write-through-a-value-read-out-of-an-immutable-list-is-blamed-as-immutable.maxon:17:14: the consumes parameter 'value' of '(List with Element).append' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: an-element-handed-back-by-a-call-over-an-array-of-frozen-boxes-is-frozen -->
`pick` returns a frozen element of the array, so writing through the binding `held` is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(items FrozenBoxes) returns frozen with Box
	return (try items.get(0) otherwise panic("empty")).clone()
end 'pick'

function main() returns ExitCode
	var items = FrozenBoxes.create(0)
	var pinned = freeze(Box.create(1))
	items.push(pinned)
	var held = pick(items)
	held.n = 5
	print("{held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:23:2: 'held.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-declared-generic-over-a-tuple-of-its-parameter-takes-frozen-and-mutable-arguments-and-runs -->
`add` stores clones of its arguments in a tuple of the declared generic's `T`, so frozen and plain arguments both fit one declaration.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pairs uses T
	typealias Pair = (T, T)
	typealias Items = List with Pair
	var items as Items

	static function create() returns Self
		return Self{items: Items.create()}
	end 'create'

	function add(mutates self, first T, second T) where T implements Copyable
		self.items.append((first.clone(), second.clone()))
	end 'add'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Pairs'

typealias FrozenPairs = Pairs with Box

typealias BoxPairs = Pairs with Box

function main() returns ExitCode
	let a = freeze(Box.create(1))
	let b = freeze(Box.create(2))
	var frozen = FrozenPairs.create()
	frozen.add(a, second: b)
	let c = Box.create(3)
	let d = Box.create(4)
	var plain = BoxPairs.create()
	plain.add(c, second: d)
	print("{frozen.size()} {plain.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: a-declared-generic-over-a-tuple-of-its-parameter-refuses-a-frozen-argument-at-a-plain-instance -->
`BoxPairs.add` stores its arguments into the plain items of a `(Box, Box)` tuple, so a frozen first argument is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pairs uses T
	typealias Pair = (T, T)
	typealias Items = List with Pair
	var items as Items

	static function create() returns Self
		return Self{items: Items.create()}
	end 'create'

	function add(mutates self, consumes first T, consumes second T)
		self.items.append((first, second))
	end 'add'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Pairs'

typealias BoxPairs = Pairs with Box

function main() returns ExitCode
	let a = freeze(Box.create(1))
	let d = Box.create(4)
	var plain = BoxPairs.create()
	plain.add(a, second: d)
	print("{plain.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:36:12: the consumes parameter 'first' of '(Pairs with T).add' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-item-of-a-tuple-parameter-returned-as-a-plain-box-is-refused -->
`leak` returns `pair.0`, a frozen box, as a plain `Box`, which is refused where it is returned.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function leak(consumes pair (frozen with Box, Box)) returns Box
	return pair.0
end 'leak'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var got = leak((a, b))
	got.n = 9
	print("{got.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:2: Cannot return 'frozen with Box' from function declared to return 'Box'
```

<!-- test: a-frozen-item-of-a-list-of-tuples-returned-as-a-plain-box-is-refused -->
The frozen item reaches the result through the list, and the list's element type names it, so returning it as a plain `Box` is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias Mixed = (frozen with Box, Box)

typealias MixedList = List with Mixed

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function firstOf(list MixedList) returns Box
	let first = try list.get(0) otherwise panic("empty")
	return first.0
end 'firstOf'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var mixed = MixedList.create()
	mixed.append((a, b))
	var got = firstOf(mixed)
	got.n = 9
	print("{got.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:18:2: Cannot return 'frozen with Box' from function declared to return 'Box'
```

<!-- test: a-tuple-with-a-frozen-item-returned-as-a-plain-tuple-refused -->
The tuple literal `(a, b)` with a frozen first item is not a `(Box, Box)`, so `widen` refuses it at the call.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function widen(pair (Box, Box)) returns (Box, Box)
	return pair.clone()
end 'widen'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var wide = widen((a, b))
	print("{wide.0.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/regions-generic-flows/a-tuple-with-a-frozen-item-returned-as-a-plain-tuple-refused.maxon:19:20: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-frozen-item-copied-into-a-plain-result-tuple-is-refused -->
Building `(pair.0, pair.1)` for a `(Box, Box)` result puts the frozen first item into a plain item.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function widen(consumes pair (frozen with Box, Box)) returns (Box, Box)
	return (pair.0, pair.1)
end 'widen'

function main() returns ExitCode
	var a = freeze(Box.create(1))
	var b = Box.create(2)
	var wide = widen((a, b))
	print("{wide.0.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:10: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-nested-array-of-another-element-type-is-another-type -->
`Bag.Items` is `Array with Box` for `BoxBag`; an `Array with (frozen with Box)` is a different type, so the argument is refused as a type mismatch.

```maxon
typealias Tally = int(0 to u64.max)

typealias FrozenBoxes = Array with (frozen with Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Bag uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function absorb(mutates self, consumes more Items)
		self.items = more
	end 'absorb'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Bag'

typealias BoxBag = Bag with Box

function main() returns ExitCode
	var bag = BoxBag.create()
	var frozen = FrozenBoxes.create(0)
	var pinned = freeze(Box.create(1))
	frozen.push(pinned)
	bag.absorb(frozen)
	print("{bag.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:38:6: argument type mismatch for 'more': expected 'Array with Box', got 'FrozenBoxes'
```

<!-- test: a-closure-writing-its-frozen-parameter-is-refused -->
`Step` takes `T`, which `FrozenVisitor` fixes to a frozen `Box`; the closure's parameter is that frozen box and `bump` writes its parameter, so the call inside the closure is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Visitor uses T
	typealias Step = function(T) returns Tally
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function visit(mutates self, item T, step Step)
		self.total = try self.total + step(item) otherwise panic("out of range")
	end 'visit'

	function sum() returns Tally
		return self.total
	end 'sum'
end 'Visitor'

typealias FrozenVisitor = Visitor with (frozen with Box)

function bump(mutates b Box) returns Tally
	b.n = try b.n + 1 otherwise panic("out of range")
	return b.n
end 'bump'

function main() returns ExitCode
	var visitor = FrozenVisitor.create()
	var pinned = freeze(Box.create(1))
	visitor.visit(pinned, step: function(b frozen with Box) gives bump(b))
	print("{visitor.sum()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-generic-flows/a-closure-writing-its-frozen-parameter-is-refused.maxon:39:69: the mutates parameter 'b' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-closure-that-reads-its-parameter-runs-for-an-immutable-instance -->
A closure that only reads its parameter is given the frozen box, which a parameter that is only read takes.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Visitor uses T
	typealias Step = function(T) returns Tally
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function visit(mutates self, item T, step Step)
		self.total = try self.total + step(item) otherwise panic("out of range")
	end 'visit'

	function sum() returns Tally
		return self.total
	end 'sum'
end 'Visitor'

typealias FrozenVisitor = Visitor with Box

function main() returns ExitCode
	var visitor = FrozenVisitor.create()
	let pinned = freeze(Box.create(1))
	visitor.visit(pinned, step: function(b Box) gives b.n)
	print("{visitor.sum()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-fresh-value-returned-through-a-local-as-a-frozen-result-is-refused -->
A fresh box is a plain box, so a function that returns a frozen box freezes it before returning it, through a local too.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function viaLocal() returns frozen with Box
	let fresh = Box.create(1)
	return fresh
end 'viaLocal'

function main() returns ExitCode
	let a = viaLocal()
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:14:2: Cannot return 'Box' from function declared to return 'frozen with Box'
```

<!-- test: a-fresh-value-in-a-frozen-field-initializer-is-refused -->
A field of a frozen type holds frozen data, so its initializer is frozen first.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export var held as frozen with Box

	static function create() returns Self
		return Self{held: Box.create(1)}
	end 'create'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	print("{shelf.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:15: cannot assign a value of type 'Box' to field 'held' of 'Shelf', which holds 'frozen with Box'
```

<!-- test: a-fresh-value-assigned-to-a-frozen-field-is-refused -->
So is a later assignment to it.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export var held as frozen with Box

	static function create() returns Self
		return Self{held: freeze(Box.create(1))}
	end 'create'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	shelf.held = Box.create(2)
	print("{shelf.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:8: cannot assign a value of type 'Box' to field 'held' of 'Shelf', which holds 'frozen with Box'
```

<!-- test: a-fresh-value-sent-to-a-frozen-message-parameter-is-refused -->
A message takes a frozen argument in a frozen parameter, so the fresh `Leaf` is frozen first.

```maxon
typealias Tally = int(0 to u64.max)

type Leaf
	export var weight as Tally

	static function create(weight Tally) returns Self
		return Self{weight: weight}
	end 'create'
end 'Leaf'

service Reader has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function weigh(leaf frozen with Leaf) returns Tally
		return leaf.weight
	end 'weigh'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let first = try reader.weigh(Leaf.create(3)) otherwise panic("main: a fresh reader accepts its only request")
	let a = await first
	reader.stop()
	print("{a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:25: argument type mismatch for 'leaf': expected 'frozen with Leaf', got 'Leaf'
```

<!-- test: a-fresh-value-replied-from-a-frozen-message-result-is-refused -->
A reply declared frozen is frozen where it is returned.

```maxon
typealias Tally = int(0 to u64.max)

type Leaf
	export var weight as Tally

	static function create(weight Tally) returns Self
		return Self{weight: weight}
	end 'create'
end 'Leaf'

service Reader has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function make() returns frozen with Leaf
		return Leaf.create(9)
	end 'make'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	reader.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:18:3: Cannot return 'Leaf' from function declared to return 'frozen with Leaf'
```

<!-- test: a-field-assignment-into-a-frozen-instance-refuses-a-plain-value -->
`FrozenHolder` fixes `T` to a frozen `Job`, so the public field `held` holds a frozen job and the plain `loose` cannot be assigned to it.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	export var held as T

	static function wrap(consumes item T) returns Self
		return Self{held: item}
	end 'wrap'
end 'Holder'

typealias FrozenHolder = Holder with (frozen with Job)

function main() returns ExitCode
	var pinned = freeze(Job.create(1))
	var loose = Job.create(2)
	var holder = FrozenHolder.wrap(pinned)
	holder.held = loose
	print("{holder.held.number}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:9: cannot assign a value of type 'Job' to field 'held' of 'Holder', which holds 'frozen with Job'
```

<!-- test: a-field-assignment-into-an-immutable-instance-takes-a-frozen-value-and-runs -->
The field takes a thawed copy of a frozen job, and a second holder of the same type takes a plain one.

```maxon
typealias Tally = int(0 to u64.max)

type Job
	export var number as Tally

	static function create(number Tally) returns Self
		return Self{number: number}
	end 'create'
end 'Job'

type Holder uses T
	export var held as T

	static function wrap(item T) returns Self where T implements Copyable
		return Self{held: item.clone()}
	end 'wrap'
end 'Holder'

typealias FrozenHolder = Holder with Job

typealias PlainHolder = Holder with Job

function main() returns ExitCode
	let pinned = freeze(Job.create(1))
	let other = freeze(Job.create(3))
	var holder = FrozenHolder.wrap(pinned)
	holder.held = thaw(other)
	let loose = Job.create(2)
	var plain = PlainHolder.wrap(loose)
	let next = Job.create(4)
	plain.held = next
	print("{holder.held.number} {plain.held.number}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4
```

<!-- test: a-method-of-the-library-that-stores-its-parameter-refuses-frozen-data -->
`Slots.put` keeps `value` in a slot of the array, so the frozen `pinned` is refused at the call.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxSlots = Slots with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var slots = BoxSlots.create(1)
	let pinned = freeze(Box.create(1))
	try slots.put(0, value: pinned) otherwise panic("put")
	print("{slots.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:17:26: the consumes parameter 'value' of '(Slots with T).put' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-factory-of-the-library-that-stores-its-parameter-refuses-frozen-data -->
`Slots.from` builds a record around the array it is given, so the frozen `values` is refused at the call.

```maxon
typealias Tally = int(0 to u64.max)

typealias BoxSlots = Slots with Box

typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let values = freeze(BoxArray.create(0))
	let slots = BoxSlots.from(values)
	print("{slots.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:18:28: the consumes parameter 'values' of '(Slots with T).from' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-generic-function-declared-to-return-a-frozen-box-hands-back-frozen-data -->
`frozenRow` is generic and returns a frozen box, so a call to it gives frozen data that `bump`, which writes its parameter, refuses.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function frozenRow(_ T) uses T returns frozen with Box
	let fresh = freeze(Box.create(1))
	return fresh
end 'frozenRow'

function bump(mutates box Box) returns Tally
	box.n = try box.n + 1 otherwise panic("out of range")
	return box.n
end 'bump'

function main() returns ExitCode
	print("{bump(frozenRow(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-generic-flows/a-generic-function-declared-to-return-a-frozen-box-hands-back-frozen-data.maxon:23:15: the mutates parameter 'box' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-generic-function-declared-to-return-isolated-hands-back-an-isolated-value -->
`make` is generic and returns a box, which the local `region` holds and `Vault.wrap` consumes.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Vault
	export var held as Box

	static function wrap(consumes box Box) returns Self
		return Self{held: box}
	end 'wrap'
end 'Vault'

function make(_ T) uses T returns Box
	let fresh = Box.create(1) as Box
	return fresh
end 'make'

function main() returns ExitCode
	let region = make(1)
	let vault = Vault.wrap(region)
	print("{vault.held.n}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-consumed-parameter-bound-to-a-local-is-released-once-by-a-factory -->
`create` binds its `consumes T` parameter to a local `m` and stores `m`, so the record lives in the box once and is released once when `b` ends: `seen` is 1 and no allocation is left over.

```maxon
typealias Count = int(0 to 255)

type Item
	export var label as String

	static function create(consumes label String) returns Self
		return Self{label: label}
	end 'create'
end 'Item'

type Box uses T
	export var slot as T
	export var seen as Count

	static function create(consumes first T) returns Self
		let m = first
		return Self{seen: 1, slot: m}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(Item.create("a label long enough to be a heap string"))
	return b.seen as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: a-consumed-parameter-bound-to-a-local-is-released-once-by-a-replacing-method -->
`replace` binds its `consumes T` parameter to a local and assigns it over the slot, so the old record is released by the assignment and the new one by the end of `b`: `seen` is 2 and no allocation is left over.

```maxon
typealias Count = int(0 to 255)

type Item
	export var label as String

	static function create(consumes label String) returns Self
		return Self{label: label}
	end 'create'
end 'Item'

type Box uses T
	export var slot as T
	export var seen as Count

	static function create(consumes first T) returns Self
		return Self{seen: 1, slot: first}
	end 'create'

	export function replace(mutates self, consumes next T) where T implements Droppable
		let m = next
		self.slot = m
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'replace'
end 'Box'

function main() returns ExitCode
	var b = Box.create(Item.create("a label long enough to be a heap string"))
	b.replace(Item.create("another label long enough to be a heap string"))
	return b.seen as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: a-consumed-parameter-bound-to-a-local-is-released-once-by-an-appending-method -->
`add` binds its `consumes T` parameter to a local and appends it to the list, so each record lives in the list once and is released once when `b` ends: `seen` is 2 and no allocation is left over.

```maxon
typealias Count = int(0 to 255)

type Item
	export var label as String

	static function create(consumes label String) returns Self
		return Self{label: label}
	end 'create'
end 'Item'

type Box uses T
	export typealias Items = List with T
	export var items as Items
	export var seen as Count

	static function create() returns Self
		return Self{items: Items.create(), seen: 0}
	end 'create'

	export function add(mutates self, consumes item T)
		let m = item
		self.items.append(m)
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'add'
end 'Box'

typealias ItemBox = Box with Item

function main() returns ExitCode
	var b = ItemBox.create()
	b.add(Item.create("a label long enough to be a heap string"))
	b.add(Item.create("another label long enough to be a heap string"))
	return b.seen as ExitCode
end 'main'
```
```exitcode
2
```
