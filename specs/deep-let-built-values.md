---
feature: deep-let-built-values
status: experimental
keywords: [let, field, record, String, var, fresh value]
category: type-system
---

# A `var` may take what a `let` field holds

## Documentation

A `let` field is a name that is never reassigned, and the record it holds is written like any other: a `var` bound
to a `let` field's record writes what the field holds. A record or a `String` that a function builds from the text
it reads out of a `let` field is a value of its own.

A `var` field's record can be moved out: `let old = self.log` followed by `self.log = Log.create()` leaves `old` as
the record's only holder, and a `let` field may take it. A `let` field takes any record, so statements between the
load and the store, a read of the field and a record some other holder also names change nothing: every holder
reads the same record.

## Tests

<!-- test: a-record-built-from-strings-read-out-of-a-let-field-is-writable -->
A `let` field's `String` is copied into a request that a call hands back, inside an exchange, inside a union. The
caller binds the exchange to a `var` and writes it.

```maxon
typealias Tally = int(0 to 1000000)

type Arrived
	export let body as String
	export let flag as bool

	static function create(body String, flag bool) returns Arrived
		return Arrived{body: body.clone(), flag: flag}
	end 'create'
end 'Arrived'

type Request
	var body as String
	let path as String

	static function create(path String) returns Request
		return Request{body: "", path: path.clone()}
	end 'create'

	function setBody(mutates self, text String)
		self.body = text.clone()
	end 'setBody'
end 'Request'

type Exchange
	export var stage as Tally
	let parsed as Request

	static function create(parsed Request) returns Exchange
		return Exchange{stage: 0, parsed: parsed.clone()}
	end 'create'

	function bump(mutates self)
		self.stage = try self.stage + 1 otherwise panic("out of range")
	end 'bump'
end 'Exchange'

union Arrival
	forExchange(exchange Exchange)
	forNothing(flag bool)
end 'Arrival'

function exchangeFor(arrived Arrived) returns Exchange
	var request = Request.create("p")
	request.setBody(arrived.body)
	return Exchange.create(request)
end 'exchangeFor'

function arrive(arrived Arrived) returns Arrival
	if arrived.flag 'nothing'
		return Arrival.forNothing(true)
	end 'nothing'
	return Arrival.forExchange(exchangeFor(arrived))
end 'arrive'

function next(arrived Arrived) returns Exchange
	let arrival = arrive(arrived)
	match arrival 'which'
		forExchange(exchange) then return exchange.clone()
		forNothing then print("none\n")
	end 'which'
	panic("unreachable")
end 'next'

function main() returns ExitCode
	let arrived = Arrived.create("hi", flag: false)
	var exchange = next(arrived)
	exchange.bump()
	exchange.stage = try exchange.stage + 1 otherwise panic("out of range")
	return try exchange.stage as ExitCode otherwise panic("exchange.stage is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: a-let-fields-own-record-is-written-through-a-var -->
The twin: the record a `let` field holds is the field's own, and a `var` bound to it writes it.

```maxon
typealias Tally = int(0 to 1000000)

type Settings
	export var level as Tally

	static function create(level Tally) returns Settings
		return Settings{level: level}
	end 'create'
end 'Settings'

type Owner
	export let settings as Settings

	static function create(settings Settings) returns Owner
		return Owner{settings: settings.clone()}
	end 'create'
end 'Owner'

function main() returns ExitCode
	let owner = Owner.create(Settings.create(1))
	var copy = owner.settings
	copy.level = 2
	return copy.level as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: a-local-bound-to-a-let-fields-record-is-assigned-to-a-var -->
The `let` local `held` names the `let` field's own record. Assigning it to an existing `var` binds the record to a writer exactly as declaring the `var` from it would.

```maxon
typealias Tally = int(0 to 1000000)

type Settings
	export var level as Tally

	static function create(level Tally) returns Settings
		return Settings{level: level}
	end 'create'
end 'Settings'

type Owner
	export let settings as Settings

	static function create(settings Settings) returns Owner
		return Owner{settings: settings.clone()}
	end 'create'
end 'Owner'

function main() returns ExitCode
	let owner = Owner.create(Settings.create(1))
	let held = owner.settings
	var copy = Settings.create(5)
	copy = held
	copy.level = 2
	return copy.level as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: a-fresh-record-is-assigned-to-a-var -->
A record a function builds is the `var`'s own, so assigning it is accepted.

```maxon
typealias Tally = int(0 to 1000000)

type Settings
	export var level as Tally

	static function create(level Tally) returns Settings
		return Settings{level: level}
	end 'create'
end 'Settings'

function main() returns ExitCode
	var copy = Settings.create(5)
	copy = Settings.create(6)
	copy.level = 2
	return copy.level as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: a-field-record-swapped-out-is-stored-into-a-let-field -->
`let old = self.log` followed by `self.log = Log.create()` moves the record out of the field: the replacement is a
fresh value, nothing else holds the old record, so `old` is its only holder and a `let` field may take it.

```maxon
typealias NameList = Array with ByteArray

type Told
	export var names as NameList

	static function create() returns Self
		return Self{names: NameList.create(0)}
	end 'create'

	function note(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
	end 'note'
end 'Told'

type Log
	export var told as Told

	static function create() returns Self
		return Self{told: Told.create()}
	end 'create'
end 'Log'

type KeepLog
	export let log as Log

	static function create(log Log) returns Self
		return Self{log: log.clone()}
	end 'create'
end 'KeepLog'

type Holder
	var log as Log

	static function create() returns Self
		return Self{log: Log.create()}
	end 'create'

	function note(mutates self, name frozen with ByteArray)
		self.log.told.note(name)
	end 'note'

	function closeWhole(mutates self) returns KeepLog
		let old = self.log.clone()
		self.log = Log.create()
		return KeepLog.create(old)
	end 'closeWhole'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.note(freeze(b"a"))
	let kept = holder.closeWhole()
	return try kept.log.told.names.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: unrelated-work-between-the-swap-load-and-store-is-accepted -->
Statements that neither read nor write the field, the old record, or anything that reaches them may sit between the
load and the store: the old record is still the only holder when the replacement lands.

```maxon
typealias Count = int(0 to 1000)

typealias NameList = Array with ByteArray

type Told
	export var names as NameList

	static function create() returns Self
		return Self{names: NameList.create(0)}
	end 'create'

	function note(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
	end 'note'
end 'Told'

type Log
	export var told as Told

	static function create() returns Self
		return Self{told: Told.create()}
	end 'create'
end 'Log'

type KeepLog
	export let log as Log

	static function create(log Log) returns Self
		return Self{log: log.clone()}
	end 'create'
end 'KeepLog'

type Holder
	var log as Log
	var generation as Count

	static function create() returns Self
		return Self{log: Log.create(), generation: 0}
	end 'create'

	function note(mutates self, name frozen with ByteArray)
		self.log.told.note(name)
	end 'note'

	function closeWhole(mutates self) returns KeepLog
		let old = self.log.clone()
		let next = self.generation + 1
		self.generation = try next as Count otherwise panic("out of range")
		self.log = Log.create()
		return KeepLog.create(old)
	end 'closeWhole'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.note(freeze(b"a"))
	let kept = holder.closeWhole()
	return try kept.log.told.names.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-record-another-holder-also-names-is-swapped-out-and-kept -->
<!-- skip: language difference: a value has one owner, so where maxon's two names share one record by a reference count and each sees the other's writes, the converted program's .clone(), which fix writes where the names would overlap, is a copy that changes alone (docs/DIFFERENCES.md: A value has one owner) -->
The `Holder` was built around a `Log` that `main` still names. Swapping the field leaves that second holder with the old record, and the `let` field keeps it: a write through `shared` is read through `kept`.

```maxon
typealias NameList = Array with ByteArray

type Told
	export var names as NameList

	static function create() returns Self
		return Self{names: NameList.create(0)}
	end 'create'

	function note(name frozen with ByteArray)
		self.names.push(name)
	end 'note'
end 'Told'

type Log
	export var told as Told

	static function create() returns Self
		return Self{told: Told.create()}
	end 'create'
end 'Log'

type KeepLog
	export let log as Log

	static function create(log Log) returns Self
		return Self{log: log}
	end 'create'
end 'KeepLog'

type Holder
	var log as Log

	static function create(log Log) returns Self
		return Self{log: log}
	end 'create'

	function note(name frozen with ByteArray)
		self.log.told.note(name)
	end 'note'

	function closeWhole() returns KeepLog
		let old = self.log
		self.log = Log.create()
		return KeepLog.create(old)
	end 'closeWhole'
end 'Holder'

function main() returns ExitCode
	let shared = Log.create()
	let holder = Holder.create(shared)
	holder.note(b"a")
	let kept = holder.closeWhole()
	shared.told.note(b"b")
	return kept.log.told.names.count() as ExitCode
end 'main'
```
```exitcode
2
```
