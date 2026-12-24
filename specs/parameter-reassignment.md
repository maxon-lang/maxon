---
feature: parameter-reassignment
status: stable
keywords: [parameter, let, reassign, assignment, mutates, E2013]
category: statements
---

# Parameters Are `let`

## Documentation

A parameter is a `let` binding: reassigning it is **E2013**, whether the statement is a plain assignment
(`n = n + 1`), a store of a fresh record (`r = Row.create(9)`), or a method that writes a value in place
(`s = "{s}!"` over a `String` parameter). Writing THROUGH a record parameter, a field store (`p.field = x`) or a
mutating call on a field (`p.items.push(x)`), is not a reassignment of the parameter, and needs `mutates` as any
write to the caller's record does.

```text
error E2013: <fragment>:5:2: 'n' cannot be changed because 'n' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

A parameter the function does reassign is declared `mutates` before its type, whatever the type is: a number, a
`bool`, an enum, a `String`, a record, or a type parameter `T` (whose old value is dropped, so the body needs
`where T implements Droppable`). The caller then hands it a `var`, and sees the new value after the call
(`pass-by-reference.md`). A caller that cannot hand a `var` copies the parameter into a local `var` and reassigns the
local.

## Tests

<!-- test: error.reassigning-a-parameter-is-refused -->
```maxon
typealias Count = int(0 to 100)

function bump(n Count) returns Count
	n = try n + 1 otherwise panic("out of range")
	return n
end 'bump'

function main() returns ExitCode
	return bump(1) as ExitCode
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.reassigning-a-parameter-is-refused.maxon:5:2: 'n' cannot be changed because 'n' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.reassigning-a-record-parameter-is-refused -->
```maxon
typealias Count = int(0 to 1000)

type Row
	export var n as Count

	static function create(n Count) returns Row
		return Row{n: n}
	end 'create'
end 'Row'

function swap(r Row) returns Count
	r = Row.create(9)
	return r.n
end 'swap'

function main() returns ExitCode
	return try swap(Row.create(1)) as ExitCode otherwise panic("swap(Row.create(1)) is not an exit code")
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.reassigning-a-record-parameter-is-refused.maxon:13:2: 'r' cannot be changed because 'r' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.reassigning-a-string-parameter-is-refused -->
```maxon
function shout(s String)
	s = "{s}!"
	print("{s}\n")
end 'shout'

function main() returns ExitCode
	shout("hey")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.reassigning-a-string-parameter-is-refused.maxon:3:2: 's' cannot be changed because 's' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.appending-to-a-string-parameter-is-refused -->
A mutating method on a `String` parameter replaces the value the parameter holds, so it is a reassignment.
```maxon
function shout(s String)
	s = "{s}!"
	print("{s}\n")
end 'shout'

function main() returns ExitCode
	shout("hey")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.appending-to-a-string-parameter-is-refused.maxon:3:2: 's' cannot be changed because 's' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-method-reassigning-its-parameter-is-refused -->
```maxon
typealias Count = int(0 to 1000)

type Counter
	export var total as Count

	static function create() returns Counter
		return Counter{total: 0}
	end 'create'

	function add(amount Count) returns Count
		amount = try amount + 1 otherwise panic("out of range")
		return try self.total + amount otherwise panic("out of range")
	end 'add'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create()
	return try c.add(4) as ExitCode otherwise panic("c.add(4) is not an exit code")
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.a-method-reassigning-its-parameter-is-refused.maxon:12:3: 'amount' cannot be changed because 'amount' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-parameter-reassigned-on-one-branch-is-refused -->
Reassigning on one path is a reassignment: the parameter is a `let` on every path.
```maxon
typealias Count = int(0 to 100)

function clamp(n Count, high Count) returns Count
	if n > high 'over'
		n = high
	end 'over'
	return n
end 'clamp'

function main() returns ExitCode
	return clamp(9, high: 5) as ExitCode
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.a-parameter-reassigned-on-one-branch-is-refused.maxon:6:3: 'n' cannot be changed because 'n' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: a-mutates-record-parameter-may-be-reassigned -->
A `mutates` parameter may be replaced whatever its type, so the marker lifts the refusal of a record parameter:
the caller's variable holds the new record after the call, and the record it replaced, with its `String`, is dropped once.
```maxon
typealias Count = int(0 to 1000)

type Row
	export var n as Count
	export var tag as String

	static function create(n Count) returns Row
		return Row{n: n, tag: "a record built with the number {n}"}
	end 'create'
end 'Row'

function swap(mutates r Row) returns Count
	r = Row.create(9)
	return r.n
end 'swap'

function main() returns ExitCode
	var r = Row.create(1)
	let seen = swap(r)
	print("{seen} {r.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 9
```

<!-- test: a-field-store-and-a-push-through-a-record-parameter-are-writes-through -->
Writing through a record parameter changes the caller's record and does not reassign the parameter.
```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

type Row
	export var n as Count
	export var items as CountArray

	static function create(n Count) returns Row
		return Row{n: n, items: CountArray.create(0)}
	end 'create'
end 'Row'

function fill(mutates r Row)
	r.n = 7
	r.items.push(3)
end 'fill'

function main() returns ExitCode
	var r = Row.create(1)
	fill(r)
	print("{r.n} {r.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 1
```

<!-- test: a-parameter-copied-into-a-local-var-may-be-reassigned -->
The copy is a local, so the parameter is read once and the caller's value is untouched.
```maxon
typealias Count = int(0 to 100)

function bumped(n Count) returns Count
	var m = n
	m = try m + 1 otherwise panic("out of range")
	return m
end 'bumped'

function main() returns ExitCode
	let before = 4 as Count
	let after = bumped(before)
	print("{before} {after}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 5
```

<!-- test: a-string-parameter-copied-into-a-local-var-may-be-appended-to -->
```maxon
function shouted(s String) returns String
	var t = s.clone()
	t = "{t}!"
	return t
end 'shouted'

function main() returns ExitCode
	let word = "hey"
	print("{word} {shouted(word)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hey hey!
```

<!-- test: a-mutable-parameter-takes-a-var-and-the-caller-sees-the-write -->
```maxon
typealias Count = int(0 to 100)

function bump(mutates n Count)
	n = try n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var n = 6 as Count
	bump(n)
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.a-let-handed-to-a-mutable-parameter-is-refused -->
```maxon
typealias Count = int(0 to 100)

function bump(mutates n Count)
	n = try n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	let n = 6
	bump(n)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.a-let-handed-to-a-mutable-parameter-is-refused.maxon:10:2: 'n' is a let and cannot be passed to the `mutates` parameter 'n'; bind it to a `var`
```

<!-- test: error.a-literal-handed-to-a-mutable-parameter-is-refused -->
A literal is not storage, so there is no variable for the write to reach.
```maxon
typealias Count = int(0 to 100)

function bump(mutates n Count)
	n = try n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	bump(6)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.a-literal-handed-to-a-mutable-parameter-is-refused.maxon:9:2: cannot pass a literal to a function that writes parameter 'n'; pass a `var`
```

<!-- test: error.an-expression-handed-to-a-mutable-parameter-is-refused -->
```maxon
typealias Count = int(0 to 100)

function bump(mutates n Count)
	n = try n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var a = 2 as Count
	bump(a + 1)
	return a as ExitCode
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-reassignment/error.an-expression-handed-to-a-mutable-parameter-is-refused.maxon:10:9: the 'mutates' parameter 'n' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: error.a-function-with-a-mutable-parameter-does-not-fit-an-unmarked-function-type -->
```maxon
typealias Count = int(0 to 100)

typealias Step = function(Count)

function bump(mutates n Count)
	n = 7
end 'bump'

function run(f Step)
	f(3)
end 'run'

function main() returns ExitCode
	run(bump)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/parameter-reassignment/error.a-function-with-a-mutable-parameter-does-not-fit-an-unmarked-function-type.maxon:15:2: argument type mismatch for 'f': expected 'fn(Count)', got 'fn(mutates Count)'
```

<!-- test: error.a-closure-with-a-mutable-parameter-does-not-fit-an-unmarked-function-type -->
The marker must match exactly in both directions, so a closure that declares `mutates` and only reads does not fit
`function(Count)` either.
```maxon
typealias Count = int(0 to 100)

typealias Step = function(Count) returns Count

function run(f Step) returns Count
	return f(3)
end 'run'

function main() returns ExitCode
	let r = run(function(mutates n Count) gives n)
	return r as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/parameter-reassignment/error.a-closure-with-a-mutable-parameter-does-not-fit-an-unmarked-function-type.maxon:11:10: argument type mismatch for 'f': expected 'fn(Count) returns Count', got 'fn(mutates Count) returns Count'
```

<!-- test: a-generic-body-may-reassign-a-mutates-parameter-of-its-type-parameter -->
A `mutates` parameter may be replaced whatever its type, so a generic body replaces one of type `T` as any other
body does. The old value is dropped, so the body needs `T` to be droppable, and the new value is moved in.
```maxon
function reset(mutates item T, consumes fresh T) uses T where T implements Droppable
	item = fresh
end 'reset'

function main() returns ExitCode
	var s = "old"
	reset(s, fresh: "new")
	print("{s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
new
```

<!-- test: error.a-message-parameter-may-not-be-marked-mutable -->
A message hands its arguments to another green thread, which owns them and writes nothing back, so a message parameter takes no marker: `mutable` is not a word of the language, and fails as any stray word does.
```maxon
typealias Count = int(0 to 1000)

service Counter has stopPolicy Drain
	var total as Count

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(amount mutable Count)
		self.total = self.total + amount
	end 'add'
end 'Counter'

function main() returns ExitCode
	let h = spawn Counter.create()
	try h.add(1) otherwise ignore
	h.stop()
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/parameter-reassignment/error.a-message-parameter-may-not-be-marked-mutable.maxon:11:29: Expected 'Self', 'export', 'int', '(' or a name but got 'mutable'
```

<!-- test: error.a-factory-parameter-may-not-be-marked-mutable -->
A `spawn` hands the factory's arguments to the service, which owns them and writes nothing back, so a factory parameter takes no marker: `mutable` is not a word of the language, and fails as any stray word does.
```maxon
typealias Count = int(0 to 1000)

service Counter has stopPolicy Drain
	var total as Count

	static function create(start mutable Count) returns Self
		return Self{total: start}
	end 'create'

	export function current() returns Count
		return self.total
	end 'current'
end 'Counter'

function main() returns ExitCode
	var seed = 4 as Count
	let h = spawn Counter.create(seed)
	h.stop()
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/parameter-reassignment/error.a-factory-parameter-may-not-be-marked-mutable.maxon:7:31: Expected 'Self', 'export', 'int', '(' or a name but got 'mutable'
```
