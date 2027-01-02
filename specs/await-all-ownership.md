---
feature: await-all-ownership
status: stable
keywords: [async, promise, awaitAll, awaitAllSettled, ownership]
category: concurrency
---

# Ownership of collected promises

## Documentation

A collector leaves its receiver empty when it returns or throws. As with a drain
loop, a local or field can then go out of scope without dropping any elements.
An async collector borrows the receiver exclusively until its promise ends.
Awaiting the collector guarantees that it ran. Cancelling it can prevent it
from starting.

## Tests

<!-- test: linear.collection-ends-at-call-or-await -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
type Ticket
	var number as ExitCode

	static function issue(number ExitCode) returns Self
		return Self{number: number}
	end 'issue'

	function redeem(destructs self)
		print("{self.number}\n")
	end 'redeem'
end 'Ticket'

function book() returns Ticket throws PromiseError
	return Ticket.issue(2)
end 'book'

function main() returns ExitCode
	var jobs = [async Ticket.issue(1)]
	var slots = Slots.from([async book()])
	let pending = async slots.awaitAllSettled()
	var tickets = jobs.awaitAll()
	for ticket in tickets.drain() 'tickets'
		ticket.redeem()
	end 'tickets'
	var outcomes = await pending
	for outcome in outcomes.drain() 'outcomes'
		match consumes outcome 'outcome'
			success(ticket) then ticket.redeem()
			failure(_) then panic("booking failed")
		end 'outcome'
	end 'outcomes'
	return 0
end 'main'
```
```stdout
1
2
```

<!-- test: linear.discard-requires-droppable -->
```maxon
function collect(mutates jobs Array with Promise with T) uses T
	_ = jobs.awaitAll()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/await-all-ownership/linear.discard-requires-droppable.maxon:3:11: this value is dropped by the discard, but 'Array with T' cannot be dropped ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Droppable); add the bound 'where T implements Droppable', or move it on
```

<!-- test: async.exclusive-until-await -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
function collect(mutates jobs Slots with Promise with String)
	let p = async jobs.awaitAll()
	_ = jobs.count()
	_ = await p
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/await-all-ownership/async.exclusive-until-await.maxon:4:6: use of moved value 'jobs': it is lent to the coroutine of the `async` call at 3:10 until that promise is awaited or cancelled, so await or cancel it before this use
```
