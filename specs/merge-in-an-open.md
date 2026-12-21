---
feature: merge-in-an-open
status: stable
keywords: [move, field, consumes, E3102]
category: semantics
---
# A record moved into a field

## Documentation

`built.reader = reader` moves a local record into a field of another record, and so does the same store in a function that holds the owner as a `mutates` parameter, and a call to a method that takes the record `consumes` and keeps it in its receiver. The field is then the only name for the record, whether it came straight from the local, through a second local, or from a local that was read before it moved; the moved local is not readable again (`E3102`).

## Tests

<!-- test: a-record-moved-into-a-field-is-read-through-the-field -->
`built.reader = reader` moves the local record into the field, so the field is the only name for it and it reads back what was stored. The store reads back the same where it is written in a callee that holds the owner as a `mutates` parameter.

```maxon
typealias Num = int(i64.min to i64.max)

type Reader
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Reader'

type Built
	export var reader as Reader
	export var total as Num

	static function create() returns Self
		return Self{reader: Reader.create(1), total: 0}
	end 'create'

	function adopt(mutates self, consumes next Reader)
		self.reader = next
	end 'adopt'
end 'Built'

function oneStatement() returns Num
	var built = Built.create()
	let reader = Reader.create(7)
	built.reader = reader
	return built.reader.n
end 'oneStatement'

function fill(mutates built Built, consumes reader Reader)
	built.reader = reader
end 'fill'

function throughAParameter() returns Num
	var built = Built.create()
	let reader = Reader.create(8)
	fill(built, reader: reader)
	return built.reader.n
end 'throughAParameter'

function main() returns ExitCode
	print("{oneStatement()} {throughAParameter()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 8
```

<!-- test: a-record-handed-to-a-method-that-keeps-it-is-read-through-the-receiver -->
A method that takes the record `consumes` keeps it in its receiver's field, so the receiver is the only name for it and it reads back what was handed over.

```maxon
typealias Num = int(i64.min to i64.max)

type Reader
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Reader'

type Built
	export var reader as Reader
	export var total as Num

	static function create() returns Self
		return Self{reader: Reader.create(1), total: 0}
	end 'create'

	function adopt(mutates self, consumes next Reader)
		self.reader = next
	end 'adopt'
end 'Built'

function work() returns Num
	var built = Built.create()
	let reader = Reader.create(7)
	built.adopt(reader)
	return built.reader.n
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
7
```

<!-- test: a-record-moved-into-a-local-and-then-into-a-field-is-stored -->
`merged` takes the record from `reader` in a statement of its own, and `built.reader = merged` moves it on, so the field is the only name for it and reads back what `reader` held.

```maxon
typealias Num = int(i64.min to i64.max)

type Reader
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Reader'

type Built
	export var reader as Reader
	export var total as Num

	static function create() returns Self
		return Self{reader: Reader.create(1), total: 0}
	end 'create'

	function adopt(mutates self, consumes next Reader)
		self.reader = next
	end 'adopt'
end 'Built'

function work() returns Num
	var built = Built.create()
	let reader = Reader.create(7)
	let merged = reader
	built.reader = merged
	return built.reader.n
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
7
```

<!-- test: a-record-read-before-it-is-moved-into-a-field-is-stored -->
`reader` was read once before it moves, and reading leaves it whole: the field gets the record, and `seen` is the value read before.

```maxon
typealias Num = int(i64.min to i64.max)

type Reader
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Reader'

type Built
	export var reader as Reader
	export var total as Num

	static function create() returns Self
		return Self{reader: Reader.create(1), total: 0}
	end 'create'

	function adopt(mutates self, consumes next Reader)
		self.reader = next
	end 'adopt'
end 'Built'

function work() returns Num
	var built = Built.create()
	let reader = Reader.create(7)
	let seen = reader.n
	built.reader = reader
	return try seen + built.reader.n otherwise panic("out of range")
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
14
```

<!-- test: error.a-record-moved-into-a-field-cannot-be-read-again -->
`built.reader = reader` moves the record, so `reader` is not readable after the statement.

```maxon
typealias Num = int(i64.min to i64.max)

type Reader
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Reader'

type Built
	export var reader as Reader
	export var total as Num

	static function create() returns Self
		return Self{reader: Reader.create(1), total: 0}
	end 'create'

	function adopt(mutates self, consumes next Reader)
		self.reader = next
	end 'adopt'
end 'Built'

function work() returns Num
	var built = Built.create()
	let reader = Reader.create(7)
	built.reader = reader
	return try built.reader.n + reader.n otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	print("{work()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:30: use of moved value 'reader': its ownership moved to field 'reader'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
