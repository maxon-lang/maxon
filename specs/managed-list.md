---
feature: managed-list
status: experimental
keywords: [managed-list, linked list, doubly linked, node, collection]
category: collections
---
# ManagedList

## Documentation

A `__ManagedList` is a doubly linked list with O(1) insertion, removal, and node-level access. Unlike `List`, which provides index-based access, `__ManagedList` exposes node handles (`__ManagedListNode`) that allow direct traversal and manipulation.

__ManagedList owns its nodes via reference counting. Nodes are accessed through `__ManagedListNode` handles with refcount-based lifetime.

### Creating a ManagedList

Create an empty list with an explicit element type:

```text
typealias Integer = int(i64.min to i64.max)
typealias IntManagedList = __ManagedList with Integer
var list = IntManagedList.create()
```

### Inserting Elements

Insert at the front or back, receiving a handle to the new node:

```text
let first = list.insertFirst(10)
let last = list.insertLast(30)
let middle = list.insertAfter(first, value: 20)
```

### Traversal

Use node handles to traverse the list:

```text
let node = try list.head() otherwise 'err'
  // list is empty
end 'err'
print("{node.value()}")
let next = try node.next() otherwise 'err2'
  // at end of list
end 'err2'
```

### Methods

#### insertFirst(value Element) returns __ManagedListNode

Insert a value at the front. Returns a handle to the new node.

#### insertLast(value Element) returns __ManagedListNode

Insert a value at the back. Returns a handle to the new node.

#### insertAfter(target __ManagedListNode, value Element) returns __ManagedListNode

Insert a value after the given node. Returns a handle to the new node.

#### insertBefore(target __ManagedListNode, value Element) returns __ManagedListNode

Insert a value before the given node. Returns a handle to the new node.

#### head() returns __ManagedListNode throws __ManagedListError

Get a handle to the first node. Throws `__ManagedListError.empty` if the list is empty.

#### tail() returns __ManagedListNode throws __ManagedListError

Get a handle to the last node. Throws `__ManagedListError.empty` if the list is empty.

#### remove(node __ManagedListNode) returns Element

Remove a node from the list, returning its value and freeing the node.

#### detach(node __ManagedListNode)

Detach a node from the list without freeing it.

#### count() returns Count

Get the number of elements.

#### isEmpty() returns bool

Check if the list is empty.

#### clear()

Remove all elements, freeing all nodes.

### __ManagedListNode Methods

#### value() returns Element

Get the value stored in this node.

#### setValue(v Element)

Replace the value stored in this node.

#### next() returns __ManagedListNode throws __ManagedListError

Get the next node. Throws `__ManagedListError.endOfList` if at the end.

#### prev() returns __ManagedListNode throws __ManagedListError

Get the previous node. Throws `__ManagedListError.endOfList` if at the beginning.

## Tests

<!-- test: core.create-empty -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	if list.isEmpty() 'check'
		print("{list.count()}\n")
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: core.insert-first -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertFirst(42)
	print("{node.value()}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
1
```

<!-- test: core.insert-last -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertLast(99)
	print("{node.value()}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
1
```

<!-- test: core.insert-first-multiple -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n3 = list.insertFirst(30)
	let n2 = list.insertFirst(20)
	let n1 = list.insertFirst(10)
	// Verify via node handles
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
3
```

<!-- test: core.insert-last-multiple -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Verify via node handles
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
3
```

<!-- test: core.insert-after -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertFirst(10)
	let n3 = list.insertLast(30)
	// Insert 20 after n1
	let n2 = list.insertAfter(n1, value: 20)
	// Verify order via traversal
	let cur = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{cur.value()}\n")
	let cur2 = try cur.next() otherwise 'err2'
		return 1
	end 'err2'
	print("{cur2.value()}\n")
	let cur3 = try cur2.next() otherwise 'err3'
		return 1
	end 'err3'
	print("{cur3.value()}\n")
	// Also verify n2 and n3 are valid
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
20
30
```

<!-- test: core.insert-before -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertFirst(10)
	let n3 = list.insertLast(30)
	// Insert 20 before n3
	let n2 = list.insertBefore(n3, value: 20)
	// Verify order via traversal
	let cur = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{cur.value()}\n")
	let cur2 = try cur.next() otherwise 'err2'
		return 1
	end 'err2'
	print("{cur2.value()}\n")
	let cur3 = try cur2.next() otherwise 'err3'
		return 1
	end 'err3'
	print("{cur3.value()}\n")
	// Also verify n1 and n2 are valid
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
10
20
```

<!-- test: core.remove -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Remove middle node
	let removed = list.remove(n2)
	print("{removed}\n")
	print("{list.count()}\n")
	// Verify remaining via handles
	print("{n1.value()}\n")
	print("{n3.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
2
10
30
```

<!-- test: core.detach -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Detach middle node
	list.detach(n2)
	print("{list.count()}\n")
	// Verify remaining via handles
	print("{n1.value()}\n")
	print("{n3.value()}\n")
	// Detached node still holds its value
	print("{n2.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
10
30
20
```

<!-- test: core.count -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(1)
	let n2 = list.insertLast(2)
	let n3 = list.insertLast(3)
	let n4 = list.insertLast(4)
	let n5 = list.insertLast(5)
	print("{list.count()}\n")
	// Use all handles to avoid unused variable errors
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	print("{n4.value()}\n")
	print("{n5.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
1
2
3
4
5
```

<!-- test: node.value -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertFirst(42)
	print("{node.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: node.next-prev -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Forward traversal from n1
	let fwd = try n1.next() otherwise 'err'
		return 1
	end 'err'
	print("{fwd.value()}\n")
	let fwd2 = try fwd.next() otherwise 'err2'
		return 1
	end 'err2'
	print("{fwd2.value()}\n")
	// Backward traversal from n3
	let back = try n3.prev() otherwise 'err3'
		return 1
	end 'err3'
	print("{back.value()}\n")
	let back2 = try back.prev() otherwise 'err4'
		return 1
	end 'err4'
	print("{back2.value()}\n")
	// Use n2 to avoid unused warning
	print("{n2.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
30
20
10
20
```

<!-- test: node.set-value -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertFirst(10)
	print("{node.value()}\n")
	node.setValue(99)
	print("{node.value()}\n")
	// Verify through list head too
	let h = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{h.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
99
99
```

<!-- test: node.set-value-old-survives -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias StringManagedList = __ManagedList with String

function main() returns ExitCode
	let list = StringManagedList.create()
	let node = list.insertFirst("hello world!!!!!!!!!!!!!!")
	let old = node.value()
	node.setValue("replacement!!!!!!!!!!!!!!")
	print("{old}\n")
	print("{node.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world!!!!!!!!!!!!!!
replacement!!!!!!!!!!!!!!
```

<!-- test: core.clear -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(1)
	let n2 = list.insertLast(2)
	let n3 = list.insertLast(3)
	// Verify nodes exist before clear
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	list.clear()
	if list.isEmpty() 'check'
		print("{list.count()}\n")
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
1
2
3
0
```

<!-- test: core.head-empty-throws -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	if let node = try list.head() 'try'
		print("{node.value()}\n")
		return 1
	end 'try' else 'err'
		print("caught\n")
		return 0
	end 'err'
end 'main'
```
```exitcode
0
```
```stdout
caught
```

<!-- test: core.tail-empty-throws -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	if let node = try list.tail() 'try'
		print("{node.value()}\n")
		return 1
	end 'try' else 'err'
		print("caught\n")
		return 0
	end 'err'
end 'main'
```
```exitcode
0
```
```stdout
caught
```

<!-- test: node.next-end-throws -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertFirst(42)
	// Use the node handle
	print("{node.value()}\n")
	let h = try list.head() otherwise 'err'
		return 1
	end 'err'
	// Try to go past end
	if let after = try h.next() 'try'
		print("{after.value()}\n")
		return 1
	end 'try' else 'err2'
		print("caught\n")
		return 0
	end 'err2'
end 'main'
```
```exitcode
0
```
```stdout
42
caught
```

<!-- test: node.prev-begin-throws -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let node = list.insertFirst(42)
	// Use the node handle
	print("{node.value()}\n")
	let h = try list.head() otherwise 'err'
		return 1
	end 'err'
	// Try to go before beginning
	if let before = try h.prev() 'try'
		print("{before.value()}\n")
		return 1
	end 'try' else 'err2'
		print("caught\n")
		return 0
	end 'err2'
end 'main'
```
```exitcode
0
```
```stdout
42
caught
```

<!-- test: core.reinsert-first -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Move n3 to front: 30, 10, 20
	list.reinsertFirst(n3)
	let cur = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{cur.value()}\n")
	let cur2 = try cur.next() otherwise 'err2'
		return 1
	end 'err2'
	print("{cur2.value()}\n")
	let cur3 = try cur2.next() otherwise 'err3'
		return 1
	end 'err3'
	print("{cur3.value()}\n")
	// Use n1 and n2 to avoid unused warnings
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
30
10
20
10
20
```

<!-- test: core.reinsert-last -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Move n1 to back: 20, 30, 10
	list.reinsertLast(n1)
	let cur = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{cur.value()}\n")
	let cur2 = try cur.next() otherwise 'err2'
		return 1
	end 'err2'
	print("{cur2.value()}\n")
	let cur3 = try cur2.next() otherwise 'err3'
		return 1
	end 'err3'
	print("{cur3.value()}\n")
	// Use n2 and n3 to avoid unused warnings
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
30
10
20
30
```

<!-- test: core.remove-head -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Remove head node
	let removed = list.remove(n1)
	print("{removed}\n")
	print("{list.count()}\n")
	let h = try list.head() otherwise 'err'
		return 1
	end 'err'
	print("{h.value()}\n")
	// Use n2 and n3 to avoid unused warnings
	print("{n2.value()}\n")
	print("{n3.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
2
20
20
30
```

<!-- test: core.remove-tail -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let n3 = list.insertLast(30)
	// Remove tail node
	let removed = list.remove(n3)
	print("{removed}\n")
	print("{list.count()}\n")
	let t = try list.tail() otherwise 'err'
		return 1
	end 'err'
	print("{t.value()}\n")
	// Use n1 and n2 to avoid unused warnings
	print("{n1.value()}\n")
	print("{n2.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
30
2
20
10
20
```

<!-- test: core.remove-all -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntManagedList = __ManagedList with Integer

function main() returns ExitCode
	let list = IntManagedList.create()
	let n1 = list.insertLast(10)
	let n2 = list.insertLast(20)
	let removed1 = list.remove(n1)
	let removed2 = list.remove(n2)
	print("{removed1}\n")
	print("{removed2}\n")
	print("{list.count()}\n")
	if list.isEmpty() 'check'
		print("empty\n")
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
0
empty
```
