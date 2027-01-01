---
feature: array-boxed-elements
status: stable
keywords: [array, element, boxed, instance, constant, library]
category: type-system
---

# Whether an Array's Elements Are Boxed

## Documentation

`__Builtins.elementsAreBoxed()` answers whether an array holds an element of the enclosing type's one type parameter as one
pointer to a box. An `if` on it, or on `not` of it, runs one arm for each element type, and the arm that an element type does not
take makes no instance for it. The library alone calls it.

The call asks how the element is laid out, as `sizeof` does: a static let that asks is one for each instance of its type, and code
that asks must be given the element type.

Where it holds, `__Builtins.boxesAsAddresses(array)` is the array itself, seen as an array of the addresses, and
`__Builtins.boxComparatorAsAddresses(cmp)` a comparator of the elements, seen as one of the addresses. The library's sorts move boxed
elements by them. An element type held any other way traps there, and the library alone calls them. The view of the array is lent,
never moved, and the view of the comparator borrows what its closure captured.

## Tests

<!-- test: elements-are-boxed-answers-in-a-static-method-that-names-no-element -->
<!-- tier: stdlib -->
The answer is part of what tells two instances apart, so a method whose signature names no element answers for each type.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

typealias Rows = Array with SmallArray

extension Array
	static function kind() returns String
		if __Builtins.elementsAreBoxed() then return "boxed"
		return "held"
	end 'kind'
end 'Array'

type Keyed uses Element where Element implements Hashable
	let item as Element

	static function storageHashed() returns bool
		return __Builtins.elementsHashAsStorage()
	end 'storageHashed'
end 'Keyed'

typealias NumberKeyed = Keyed with Small

typealias TextKeyed = Keyed with String

function main() returns ExitCode
	print("{Rows.kind()} {SmallArray.kind()}\n")
	print("{TextKeyed.storageHashed()} {NumberKeyed.storageHashed()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
boxed held
false true
```

<!-- test: a-static-let-that-asks-an-instance-constant-is-one-for-each-instance -->
<!-- tier: stdlib -->
A static let whose closure asks about its type's element answers for the element type of the instance that reads it, as one that
asks its `sizeof` does. A closure reads the `Hashable` bound of the type it is written in.
```maxon
typealias Small = int(0 to 1000)

type Holder uses Element
	let item as Element

	static let known = function() returns String gives "boxed" if __Builtins.elementsAreBoxed() else "held"

	static function told() returns String
		return "{known()}"
	end 'told'
end 'Holder'

type Keyed uses Element where Element implements Hashable
	let item as Element

	static let known = function() returns String gives "storage" if __Builtins.elementsHashAsStorage() else "each"

	static function told() returns String
		let asked = function() returns String gives "storage" if __Builtins.elementsHashAsStorage() else "each"
		return "{known()} {asked()}"
	end 'told'
end 'Keyed'

typealias NumberHolder = Holder with Small

typealias RowHolder = Holder with StringArray

typealias NumberKeyed = Keyed with Small

typealias TextKeyed = Keyed with String

function main() returns ExitCode
	print("{NumberHolder.told()} {RowHolder.told()}\n")
	print("{NumberHolder.known()} {RowHolder.known()}\n")
	print("{NumberKeyed.told()}, {TextKeyed.told()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
held boxed
held boxed
storage storage, each each
```

<!-- test: error.a-static-let-that-asks-an-instance-constant-is-read-through-an-instance -->
<!-- tier: stdlib -->
Read through the generic type's own name, nothing says which element the static let asks about.
```maxon
type Holder uses Element
	let item as Element

	static let known = function() returns String gives "boxed" if __Builtins.elementsAreBoxed() else "held"
end 'Holder'

function main() returns ExitCode
	print("{Holder.known()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2056: <fragment>:9:10: 'Holder.known' is one for each instance of 'Holder', since its value names the type's parameters, and nothing here says which: read it through an instance, as 'Items.known' after `typealias Items = Holder with ...`
```

<!-- test: error.a-static-that-asks-whether-elements-are-boxed-needs-the-element-type -->
<!-- tier: stdlib -->
A static method that asks is called through an instance, as one that asks the element's `sizeof` is.
```maxon
extension Array
	static function kind() returns String
		if __Builtins.elementsAreBoxed() then return "boxed"
		return "held"
	end 'kind'
end 'Array'

function main() returns ExitCode
	print("{Array.kind()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: <fragment>:10:16: 'Array' is named without type arguments and nothing binds its parameter 'Element', so 'Array.kind' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: error.a-static-that-asks-whether-elements-hash-as-storage-needs-the-element-type -->
<!-- tier: stdlib -->
```maxon
extension Array where Element implements Hashable
	static function kind() returns String
		if __Builtins.elementsHashAsStorage() then return "storage"
		return "each"
	end 'kind'
end 'Array'

function main() returns ExitCode
	print("{Array.kind()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: <fragment>:10:16: 'Array' is named without type arguments and nothing binds its parameter 'Element', so 'Array.kind' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: a-discard-in-generic-code-is-not-judged-by-the-arm-of-the-element-types-met -->
<!-- tier: stdlib -->
A statement of generic code runs at every element type, so a call it makes at its own element is not found free of effects by
the arm that the element types of this program take: `noisy` prints where its element is boxed.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

extension Array
	function noisy() returns Small
		if __Builtins.elementsAreBoxed() then print("noisy")
		return 1
	end 'noisy'

	function relayed() returns Small
		return self.noisy()
	end 'relayed'

	function drops() returns Small
		_ = self.noisy()
		_ = self.relayed()
		return 2
	end 'drops'
end 'Array'

function main() returns ExitCode
	let numbers = SmallArray from [1]
	print("{numbers.drops()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.a-discard-at-a-written-element-type-is-judged-by-the-arm-it-runs -->
<!-- tier: stdlib -->
Where the statement writes the element type, the call runs one arm, and one that does nothing there is discarded for nothing.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

extension Array
	function noisy() returns Small
		if __Builtins.elementsAreBoxed() then print("noisy")
		return 1
	end 'noisy'
end 'Array'

function main() returns ExitCode
	let numbers = SmallArray from [1]
	_ = numbers.noisy()
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:15:2: result of pure function 'Array.noisy' must be used
```

<!-- test: error.an-arm-that-the-element-type-does-not-take-is-checked -->
<!-- tier: stdlib -->
The arm that no element of the program takes is checked as the other is.
```maxon
typealias Small = int(0 to 1000)

extension Array
	function told() returns Small
		if __Builtins.elementsAreBoxed() 'boxed'
			let wrong = "one" as Small
			return wrong
		end 'boxed' else 'held'
			return 2
		end 'held'
	end 'told'
end 'Array'

function main() returns ExitCode
	let numbers = [1 as Small]
	print("{numbers.told()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: <fragment>:7:22: Cannot cast from String to int
```

<!-- test: error.an-arm-that-the-element-type-does-not-take-is-held-to-its-bounds -->
<!-- tier: stdlib -->
What the arm asks of its element is asked of the type parameter, whatever type the program gives it.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

typealias Rows = Array with SmallArray

function copied(x T) uses T returns T where T implements Copyable
	return x.clone()
end 'copied'

extension Array
	function told() returns Small
		if not __Builtins.elementsAreBoxed() 'held'
			for x in self 'each'
				_ = copied(x)
			end 'each'
		end 'held'
		return 2
	end 'told'
end 'Array'

function main() returns ExitCode
	print("{Rows.create(0).told()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: <fragment>:16:9: the type argument 'Element' for 'T' must be Copyable, but the type parameter 'Element' is not known to be Copyable: add the bound 'where Element implements Copyable'
```

<!-- test: error.elements-are-boxed-needs-a-type-parameter -->
<!-- tier: stdlib -->
Code in no type has no element to ask about.
```maxon
function main() returns ExitCode
	print("{__Builtins.elementsAreBoxed()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:3:21: Unsupported: '__Builtins.elementsAreBoxed' takes no type parameter, so it reads the one type parameter of the enclosing type or of the type an extension extends, and the code calling it has none — call it from a method of a type or extension of exactly one type parameter
```

<!-- test: error.elements-are-boxed-in-an-extension-of-an-interface -->
<!-- tier: stdlib -->
The `uses` of an interface names associated types, which are no type parameters of its extension's code.
```maxon
interface Holding uses Element
	function held() returns Element
end 'Holding'

extension Holding
	function boxed() returns bool
		return __Builtins.elementsAreBoxed()
	end 'boxed'
end 'Holding'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:21: Unsupported: '__Builtins.elementsAreBoxed' takes no type parameter, so it reads the one type parameter of the enclosing type or of the type an extension extends, and the code calling it is in an extension of an interface, whose `uses` names associated types and no type parameter — call it from a method of a type or extension of exactly one type parameter
```

<!-- test: error.elements-are-boxed-names-no-parameter -->
<!-- tier: stdlib -->
A type of two type parameters leaves it no one element to ask about.
```maxon
type Pair uses First, Second
	let first as First
	let second as Second

	static function boxed() returns bool
		return __Builtins.elementsAreBoxed()
	end 'boxed'
end 'Pair'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:21: Unsupported: '__Builtins.elementsAreBoxed' takes no type parameter, so it reads the one type parameter of the enclosing type or of the type an extension extends, and the code calling it has several — call it from a method of a type or extension of exactly one type parameter
```

<!-- test: error.elements-are-boxed-refused-outside-the-library-tiers -->
Outside `stdlib/` and `runtime/` the call is refused at the member it names. It has no public replacement.
```maxon
function main() returns ExitCode
	let boxed = __Builtins.elementsAreBoxed()
	print("{boxed}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:25: call to '__Builtins.elementsAreBoxed' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.boxes-as-addresses-refused-outside-the-library-tiers -->
Outside `stdlib/` and `runtime/` the call is refused at the member it names. It has no public replacement.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

typealias Rows = Array with SmallArray

function byCount(a SmallArray, b SmallArray) returns Ordering
	return a.count().compare(b.count())
end 'byCount'

function main() returns ExitCode
	var rows = Rows.create(0)
	rows.sortBy(byCount)
	let views = __Builtins.boxesAsAddresses(rows)
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:15:25: call to '__Builtins.boxesAsAddresses' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.box-comparator-as-addresses-refused-outside-the-library-tiers -->
Outside `stdlib/` and `runtime/` the call is refused at the member it names. It has no public replacement.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

typealias Rows = Array with SmallArray

function byCount(a SmallArray, b SmallArray) returns Ordering
	return a.count().compare(b.count())
end 'byCount'

function main() returns ExitCode
	var rows = Rows.create(0)
	rows.sortBy(byCount)
	let views = __Builtins.boxComparatorAsAddresses(byCount)
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:15:25: call to '__Builtins.boxComparatorAsAddresses' from outside the library tiers: '__Builtins' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: error.boxes-as-addresses-requires-an-array -->
<!-- tier: stdlib -->
The view is of an array of any element, and of nothing else.
```maxon
function main() returns ExitCode
	let views = __Builtins.boxesAsAddresses(5)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:25: '__Builtins.boxesAsAddresses' requires an array, but its argument is int
```

<!-- test: error.box-comparator-as-addresses-requires-a-function-that-borrows -->
<!-- tier: stdlib -->
The view is of a function value that borrows each parameter: one that a parameter may be changed by takes the address of a place, which
is no box.
```maxon
typealias Small = int(0 to 1000)

typealias SmallArray = Array with Small

typealias Changing = function(mutates SmallArray, SmallArray) returns Ordering

function told(cmp Changing) returns Small
	let views = __Builtins.boxComparatorAsAddresses(cmp)
	return 1
end 'told'

function main() returns ExitCode
	let views = __Builtins.boxComparatorAsAddresses(5)
	return told(function(mutates a SmallArray, b SmallArray) gives Ordering.equalTo)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:25: '__Builtins.boxComparatorAsAddresses' requires a function value that borrows its parameters, but its argument is function
error E3005: <fragment>:14:25: '__Builtins.boxComparatorAsAddresses' requires a function value that borrows its parameters, but its argument is int
```
