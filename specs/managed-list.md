---
feature: managed-list
status: experimental
keywords: [list, array, overwrite, remove, collection]
category: collections
---
# Elements taken out of and put over in a collection

## Documentation

`List`'s operations are specified by `specs/list.md`. This file pins two properties of the elements a collection hands out and
takes in:

- `List.removeFirst()` returns each element it removes in order, and removing every element leaves the list empty;
- a copy of an `Array` element (`get(index).clone()`) taken before `set` overwrites that element keeps the old value.

## Tests

<!-- test: a-clone-taken-before-an-overwrite-survives-it -->
A copy of an element taken before the element is overwritten still reads the old value afterwards, and the array reads the new one.
```maxon
typealias Strings = Array with String

function main() returns ExitCode
	var items = Strings.create(0)
	items.push("hello world!!!!!!!!!!!!!!")
	let old = items.get(0).clone()
	items.set(0, value: "replacement!!!!!!!!!!!!!!")
	print("{old}\n")
	print("{items.get(0)}\n")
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

<!-- test: removing-every-element-leaves-an-empty-list -->
Removing the elements one after another returns each in order and leaves the list empty.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.append(10)
	list.append(20)
	let removed1 = try list.removeFirst() otherwise 0
	let removed2 = try list.removeFirst() otherwise 0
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
