---
feature: managed-list-node-handle-lifetime
status: stable
keywords: [list, element, empty, zero]
category: collections
---

# A list holds an empty element and a zero as elements

## Documentation

A `List` holds the elements it is given, and no value of an element type marks a slot as free: an empty `String` is a real
record and a trivial element legitimately holds `0`. Each counts, and each reads back as itself.

## Tests

<!-- test: an-element-holding-a-key-into-its-own-map-through-an-interface-is-accepted -->
A map element that holds a key into the same map through an interface (`Cell` holds a `Backref`; `Holder` is one and holds the key) is accepted: a key is an index and shares nothing, so it closes no ownership cycle. The cell is taken out of the map, retargeted to the `Holder` and read through the interface, and the program stops with its tag, 1.
```maxon
typealias Small = int(0 to 255)

typealias CellPool = SlotMap with Cell

typealias CellKey = SlotKey with Cell

interface Backref
	function tag() returns Small
end 'Backref'

type Nothing implements Backref
	let mark as Small

	static function create(m Small) returns Self
		return Self{mark: m}
	end 'create'

	function tag() returns Small
		return self.mark
	end 'tag'
end 'Nothing'

type Holder implements Backref
	var back as CellKey

	static function create(k CellKey) returns Self
		return Self{back: k}
	end 'create'

	function tag() returns Small
		return 1
	end 'tag'
end 'Holder'

type Cell
	var back as Backref

	static function create(consumes b Backref) returns Self
		return Self{back: b}
	end 'create'

	function retarget(mutates self, consumes b Backref)
		self.back = b
	end 'retarget'

	function tag() returns Small
		return self.back.tag()
	end 'tag'
end 'Cell'

function main() returns ExitCode
	var pool = CellPool.create()
	let key = pool.insert(Cell.create(Nothing.create(3)))
	var cell = try pool.remove(key) otherwise panic("the slot key names no element")
	cell.retarget(Holder.create(key))
	return cell.tag() as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: an-empty-string-is-an-element-of-a-list -->
⭐ **AN EMPTY `String` IS A REAL ELEMENT.** A list holds it like any other: it counts, and it reads back as `""`, whether it was written as a
literal or taken from a binding. Nothing about an empty record marks a slot as free.
```maxon
typealias StrList = List with String

function main() returns ExitCode
	var list = StrList.create()
	list.append("")
	let s = ""
	list.append(s)
	let a = try list.get(0) otherwise return 1
	let b = try list.get(1) otherwise return 1
	print("[{a}][{b}] {list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[][] 2
```

<!-- test: a-trivial-element-of-zero-is-an-element-of-a-list -->
⭐ **A TRIVIAL ELEMENT LEGITIMATELY HOLDS `0`.** A list of small integers holds a zero like any other value: it counts, and it reads back as `0`
beside the element after it.
```maxon
typealias Small = int(0 to 100)

typealias SmallList = List with Small

function main() returns ExitCode
	var list = SmallList.create()
	list.append(0)
	list.append(7)
	let a = try list.get(0) otherwise return 1
	let b = try list.get(1) otherwise return 1
	print("{a} {b} {list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 7 2
```
