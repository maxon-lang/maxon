---
feature: acquire-state-doors
status: stable
keywords: [try, handler, borrow, iterator, move, E3186, E3102]
category: semantics
---
# A `let` whose `try` has a handler is the statement it binds

## Documentation

A `let` whose `try` has an `otherwise` handler is judged as the same statement as one without: what the `try` expression
borrows stays borrowed while the binding is used, and what it moves is moved. A number read through the expression leaves
the statement as a value, handler or not; an iterator holds the array it walks, so the array is not changed while the
iterator is used (`E3186`); an array handed to a function that takes it is not used again (`E3102`).

## Tests

<!-- test: error.an-iterator-bound-through-a-try-with-a-handler-holds-its-array -->
The handler's statements are parsed inside the `let`, and the `let` is still the statement that binds the iterator: it
holds its array, so a push to the array while the iterator is used afterwards is refused.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Holder
	export var items as NumArray

	static function create() returns Self
		var items = NumArray.create(0)
		items.push(1)
		return Self{items: items}
	end 'create'
end 'Holder'

function viaHandler() returns Num
	var j = Holder.create()
	let it = try j.items.createIterator() otherwise return 0
	j.items.push(2)
	return it.current()
end 'viaHandler'

function main() returns ExitCode
	print("{viaHandler()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:4: 'j' is borrowed by 'it', which holds a borrow of it until its scope ends, so 'j.items' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.an-array-moved-into-a-throwing-view-through-a-try-with-a-handler-is-not-pushed-to-afterwards -->
A view whose factory can throw is bound through a `try` with a handler the same way: the array moved into it is not
pushed to afterwards.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

enum ViewError implements Error
	empty
end 'ViewError'

type View
	export var items as NumArray

	static function over(consumes items NumArray) returns Self throws ViewError
		if items.isEmpty() 'none'
			throw ViewError.empty
		end 'none'
		return Self{items: items}
	end 'over'

	function first() returns Num
		return try self.items.get(0) otherwise 0
	end 'first'
end 'View'

type Holder
	export var items as NumArray

	static function create() returns Self
		var items = NumArray.create(0)
		items.push(1)
		return Self{items: items}
	end 'create'
end 'Holder'

function work() returns Num
	var j = Holder.create()
	let v = try View.over(j.items) otherwise return 0
	j.items.push(2)
	return v.first()
end 'work'

function main() returns ExitCode
	print("{work()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/acquire-state-doors/error.an-array-moved-into-a-throwing-view-through-a-try-with-a-handler-is-not-pushed-to-afterwards.maxon:38:4: 'j.items' was moved into parameter 'items' at line 37; assign 'j.items' again before using it
```

<!-- test: a-value-bound-through-a-try-with-a-handler-is-accepted -->
A number read through the open leaves the statement, handler or not.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Holder
	export var items as NumArray

	static function create() returns Self
		var items = NumArray.create(0)
		items.push(1)
		return Self{items: items}
	end 'create'
end 'Holder'

function work() returns Num
	let j = Holder.create() as Holder
	let n = try j.items.get(0) otherwise return 0
	return n
end 'work'

function main() returns ExitCode
	print("{work()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```
