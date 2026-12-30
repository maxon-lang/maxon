---
feature: array-element-drop-stamp
status: stable
keywords: [array, element, destructor, drop, promise, leak, ownership]
category: memory
---

# Dropping the elements of a local array

## Documentation

An array owns its live elements. Clearing the array or dropping it at the end of its scope
must release the resources each element owns, including those held inside a record, generic
instance, union or tuple.

The promise cases call `clear()` on the strand that started the work, with a promise still in
the array. The string case leaves the array in scope until `main` returns. The inline record
case checks that the array also handles elements that own no resources.

## Tests

<!-- test: a-local-array-of-promises-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

function main() returns ExitCode
	var held = IntPromiseArray.create(0)
	held.push(async work(1))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-throwing-promises-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias CheckedPromise = Promise with (Integer, WorkError)

typealias CheckedPromiseArray = Array with CheckedPromise

enum WorkError implements Error
	failed
end 'WorkError'

function work(n Integer) returns Integer throws WorkError
	Scheduler.yield()
	if n < 0 'negative'
		throw WorkError.failed
	end 'negative'
	return n
end 'work'

function main() returns ExitCode
	var held = CheckedPromiseArray.create(0)
	held.push(async work(1))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-records-holding-a-promise-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Job
	var running as IntPromise

	static function start(consumes running IntPromise) returns Self
		return Self{running: running}
	end 'start'
end 'Job'

typealias JobArray = Array with Job

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

function main() returns ExitCode
	var held = JobArray.create(0)
	held.push(Job.start(async work(1)))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-generic-instances-over-a-promise-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses Item
	var item as Item

	static function wrap(consumes item Item) returns Self
		return Self{item: item}
	end 'wrap'
end 'Box'

typealias PromiseBox = Box with IntPromise

typealias PromiseBoxArray = Array with PromiseBox

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

function main() returns ExitCode
	var held = PromiseBoxArray.create(0)
	held.push(PromiseBox.wrap(async work(1)))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-unions-carrying-a-promise-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

union Slot
	running(job IntPromise)
	idle
end 'Slot'

typealias SlotArray = Array with Slot

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

function main() returns ExitCode
	var held = SlotArray.create(0)
	held.push(Slot.running(async work(1)))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-tuples-holding-a-promise-reclaims-an-unawaited-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Entry = (Integer, IntPromise)

typealias EntryArray = Array with Entry

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

function main() returns ExitCode
	var held = EntryArray.create(0)
	held.push((1, async work(1)))
	held.clear()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-records-holding-a-string-releases-its-element -->
```maxon
type Label
	var text as String

	static function named(text String) returns Self
		return Self{text: text.clone()}
	end 'named'
end 'Label'

typealias LabelArray = Array with Label

function main() returns ExitCode
	var held = LabelArray.create(0)
	held.push(Label.named("held {1 + 1}"))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-array-of-inline-records-owns-nothing-to-release -->
```maxon
typealias Small = int(0 to 255)

type Cell
	let low as Small
	let high as Small

	static function of(low Small, high Small) returns Self
		return Self{low: low, high: high}
	end 'of'

	function total() returns Small
		return try (self.low + self.high) as Small otherwise panic("out of range")
	end 'total'
end 'Cell'

typealias CellArray = Array with Cell

function main() returns ExitCode
	var held = CellArray.create(0)
	held.push(Cell.of(3, high: 4))
	let cell = held.get(0)
	return cell.total() as ExitCode
end 'main'
```
```exitcode
7
```
