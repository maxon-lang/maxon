---
feature: await-all
status: stable
keywords: [async, promise, awaitAll, awaitAllSettled, Droppable]
category: concurrency
---

# Collecting promises in input order

## Documentation

Both collectors need the element's promise type to determine the result and error.
They empty an array or clear the occupied slots while preserving the slot count.

`awaitAll()` returns an array of results, or nothing for work with no result.
If the work can fail, the call throws the first error in input order after all
the work finishes. Every result and error must then be droppable.
`awaitAllSettled()` takes fallible promises and returns every outcome, including
values the caller must end explicitly.

## Tests

<!-- test: generic.linear-results-and-outcomes -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
type Receipt
	var code as ExitCode

	static function issue(code ExitCode) returns Self
		return Self{code: code}
	end 'issue'

	function redeem(destructs self)
		print("{self.code}\n")
	end 'redeem'
end 'Receipt'

union Refusal implements Error
	refund(receipt Receipt)
end 'Refusal'

function buy(code ExitCode) returns Receipt throws Refusal
	if code == 2 then throw Refusal.refund(Receipt.issue(code))
	return Receipt.issue(code)
end 'buy'

function redeemRefund(consumes reason Refusal)
	match consumes reason 'reason'
		refund(receipt) then receipt.redeem()
	end 'reason'
end 'redeemRefund'

function issueAll(mutates jobs Array with Promise with T) uses T returns Array with T
	return jobs.awaitAll()
end 'issueAll'

function settle(mutates jobs Slots with Promise with (T, E)) uses T, E returns Array with PromiseOutcome with (T, E) where E implements Error
	return jobs.awaitAllSettled()
end 'settle'

function main() returns ExitCode
	var jobs = [async Receipt.issue(1)]
	var receipts = issueAll(jobs)
	jobs.dropEmpty()
	for receipt in receipts.drain() 'issued'
		receipt.redeem()
	end 'issued'
	receipts.dropEmpty()
	var orders = Slots.from([async buy(2), async buy(3)])
	var outcomes = settle(orders)
	orders.dropEmpty()
	for outcome in outcomes.drain() 'orders'
		match consumes outcome 'outcome'
			success(receipt) then receipt.redeem()
			failure(reason) then redeemRefund(reason)
		end 'outcome'
	end 'orders'
	outcomes.dropEmpty()
	return 0
end 'main'
```
```stdout
1
2
3
```

<!-- test: generic.fallible-results -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
enum LookupError implements Error
	missing
end 'LookupError'

function lookup(present bool) returns String throws LookupError
	if not present then throw LookupError.missing
	return "found"
end 'lookup'

function collect(mutates jobs Slots with Promise with (T, LookupError)) uses T returns Array with T throws LookupError where T implements Droppable
	return try jobs.awaitAll()
end 'collect'

function main() returns ExitCode
	var jobs = Slots.from([async lookup(true)])
	let values = try collect(jobs) otherwise panic("present")
	if values.count() != 1 then return 1
	if values.get(0) != "found" then return 2
	try jobs.put(0, value: async lookup(false)) otherwise panic("drained")
	_ = try collect(jobs) otherwise (reason) 'failure'
		if reason == LookupError.missing and jobs.isEmpty(0) then return 0
		return 3
	end 'failure'
	return 4
end 'main'
```
```exitcode
0
```

<!-- test: async.collectors-carry-the-resolved-effect -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
function answer(fail bool) returns ExitCode throws PromiseError
	if fail then throw PromiseError.noSuccess
	return 7
end 'answer'

function main() returns ExitCode
	var jobs = [async answer(true)]
	var slots = Slots.from([async answer(false)])
	let collecting = async jobs.awaitAll()
	let settling = async slots.awaitAllSettled()
	let outcomes = await settling
	if outcomes.count() != 1 or not slots.isEmpty(0) then panic("settled slots")
	let code = match outcomes.get(0) 'outcome'
		success(value) gives value
		failure(_) gives 1
	end 'outcome'
	_ = try await collecting otherwise (reason) 'failed'
		if reason == PromiseError.noSuccess and jobs.isEmpty() then return code
		return 2
	end 'failed'
	return 3
end 'main'
```
```exitcode
7
```

<!-- test: bounds.opaque-promises -->
```maxon
function collect(mutates jobs Array with P) uses P where P implements Awaitable
	_ = jobs.awaitAll()
end 'collect'

function settle(mutates jobs Slots with P) uses P where P implements FallibleAwaitable
	_ = jobs.awaitAllSettled()
end 'settle'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/await-all/bounds.opaque-promises.maxon:3:11: 'jobs.awaitAll' needs a known result and error type: use elements of type 'Promise with T' or 'Promise with (T, E)' in place of 'P'
error E3005: specs/await-all/bounds.opaque-promises.maxon:7:11: 'jobs.awaitAllSettled' needs a known result and error type: use elements of type 'Promise with T' or 'Promise with (T, E)' in place of 'P'
```

<!-- test: bounds.nonpromises -->
```maxon
function collect(mutates jobs Slots with ExitCode, mutates values Array with String)
	_ = jobs.awaitAll()
	_ = values.awaitAllSettled()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/await-all/bounds.nonpromises.maxon:3:11: 'jobs.awaitAll' needs a known result and error type: use elements of type 'Promise with T' or 'Promise with (T, E)' in place of 'ExitCode'
error E3005: specs/await-all/bounds.nonpromises.maxon:4:13: 'values.awaitAllSettled' needs a known result and error type: use elements of type 'Promise with T' or 'Promise with (T, E)' in place of 'String'
```

<!-- test: bounds.settled-needs-fallibility -->
```maxon
function settle(mutates jobs Array with Promise with String, mutates slots Slots with Promise with ExitCode)
	_ = jobs.awaitAllSettled()
	_ = slots.awaitAllSettled()
end 'settle'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-all/bounds.settled-needs-fallibility.maxon:3:11: 'awaitAllSettled' requires fallible promises, but 'Promise with String' cannot fail: use 'awaitAll()'
error E3017: specs/await-all/bounds.settled-needs-fallibility.maxon:4:12: 'awaitAllSettled' requires fallible promises, but 'Promise with ExitCode' cannot fail: use 'awaitAll()'
```

<!-- test: bounds.linear-result-and-error -->
```maxon
type Ticket
	var number as Count

	function endTicket(destructs self)
		print("{self.number}\n")
	end 'endTicket'
end 'Ticket'

union Rejected implements Error
	unused(ticket Ticket)
end 'Rejected'

function issue(mutates jobs Array with Promise with (Ticket, PromiseError)) returns Array with Ticket throws PromiseError
	return try jobs.awaitAll()
end 'issue'

function accept(mutates jobs Slots with Promise with (ExitCode, Rejected)) returns Array with ExitCode throws Rejected
	return try jobs.awaitAll()
end 'accept'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-all/bounds.linear-result-and-error.maxon:15:18: 'awaitAll' may discard 'Ticket' on failure and requires it to be Droppable: use 'awaitAllSettled()' to keep every outcome
error E3017: specs/await-all/bounds.linear-result-and-error.maxon:19:18: 'awaitAll' may discard 'Rejected' on failure and requires it to be Droppable: use 'awaitAllSettled()' to keep every outcome
```

<!-- test: bounds.generic-result-needs-droppable -->
```maxon
function collect(mutates jobs Slots with Promise with (T, PromiseError)) uses T returns Array with T throws PromiseError
	return try jobs.awaitAll()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-all/bounds.generic-result-needs-droppable.maxon:3:18: 'awaitAll' may discard 'T' on failure and requires it to be Droppable: use 'awaitAllSettled()' to keep every outcome
```

<!-- test: ownership.readonly-receivers -->
```maxon
typealias Job = Promise with (String, PromiseError)

function collect(jobs Array with Job, slots Slots with Job) throws PromiseError
	_ = try jobs.awaitAll()
	_ = slots.awaitAllSettled()
	_ = jobs.awaitAllSettled()
	_ = try slots.awaitAll()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/await-all/ownership.readonly-receivers.maxon:5:10: 'jobs' cannot be changed because 'jobs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/await-all/ownership.readonly-receivers.maxon:6:6: 'slots' cannot be changed because 'slots' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/await-all/ownership.readonly-receivers.maxon:7:6: 'jobs' cannot be changed because 'jobs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/await-all/ownership.readonly-receivers.maxon:8:10: 'slots' cannot be changed because 'slots' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: effects.fallible-needs-try -->
```maxon
function collect(mutates jobs Array with Promise with (String, PromiseError)) returns Array with String
	return jobs.awaitAll()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/await-all/effects.fallible-needs-try.maxon:3:14: throwing function requires try: 'awaitAll'
```

<!-- test: effects.fallible-slots-needs-try -->
```maxon
function collect(mutates jobs Slots with Promise with (String, PromiseError)) returns Array with String
	return jobs.awaitAll()
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/await-all/effects.fallible-slots-needs-try.maxon:3:14: throwing function requires try: 'awaitAll'
```

<!-- test: effects.infallible-rejects-try -->
```maxon
function collect(mutates jobs Slots with Promise with String)
	_ = try jobs.awaitAll() otherwise panic("failed")
end 'collect'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/await-all/effects.infallible-rejects-try.maxon:3:6: 'jobs.awaitAll()' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: effects.settled-rejects-try -->
```maxon
function settle(mutates jobs Array with Promise with (String, PromiseError))
	_ = try jobs.awaitAllSettled() otherwise panic("failed")
end 'settle'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/await-all/effects.settled-rejects-try.maxon:3:6: 'jobs.awaitAllSettled()' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: effects.void-has-no-value -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
function complete()
	return
end 'complete'

function main() returns ExitCode
	var jobs = [async complete()]
	let values = jobs.awaitAll()
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/await-all/effects.void-has-no-value.maxon:8:20: Function 'jobs.awaitAll' does not return a value
```
