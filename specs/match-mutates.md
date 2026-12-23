---
feature: match-mutates
status: experimental
keywords: [union, match, mutates, payload, borrow, exclusivity, ownership]
category: ownership
---

# `match` arms that change a payload

## Documentation

An arm of a `match` on a place the function may change binds a payload as a mutable borrow by writing `mutates` before the
name: `port(mutates p) then p.wait()`. `p = value` writes through into the payload. The marker stands on each binding it
applies to, `pair(a, mutates b)`, and only before a name.

- **The subject** is a place the function may change: a `var`, a `mutates` parameter, `self` in a `mutates self` method, a
  `var` field or an element (`E2013`, at the marker; a temporary too). The contents of a frozen value are `E3197`.
- **While the arm runs** nothing but the binding uses the subject, a read included (`E3186`), also where the payload is a
  scalar. A disjoint field stays usable, and so does the index of `xs.get(i)`.
- **The payload** is changed where it lies, never taken (`E3900`); `exchange(p, value: v)` swaps it.
- **Under `match consumes`** the marker is refused (`E3929`): each payload is already owned.

## Tests

<!-- test: error.a-let-subject -->
### A `let` subject
A `mutates` binding changes the subject's payload, so the subject must be a place the function may change.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open()
	let h = Host.port(Port.create())
	match h 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-let-subject.maxon:34:8: 'h' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/match-mutates/error.a-let-subject.maxon:34:24: 'h' cannot be changed because 'h' is a let; declare it with 'var'
```

<!-- test: error.a-plain-parameter-subject -->
### A parameter that is not `mutates`
A parameter taken to be read lends no payload to change.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(h Host)
	match h 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-plain-parameter-subject.maxon:33:8: 'h' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/match-mutates/error.a-plain-parameter-subject.maxon:33:24: 'h' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-let-field-subject -->
### A `let` field

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

type Rig
	export let host as Host

	static function create() returns Self
		return Self{host: Host.closed}
	end 'create'
end 'Rig'

function open(mutates r Rig)
	match r.host 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-let-field-subject.maxon:41:8: 'host' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/match-mutates/error.a-let-field-subject.maxon:41:24: 'host' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-temporary-subject -->
### A temporary
A value made for the match is dropped with it, so nothing would see the change.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open()
	match Host.port(Port.create()) 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-temporary-subject.maxon:33:8: 'mutates' lends a payload of the subject to change, which takes a place the function may write: a 'var', a 'mutates' parameter or a 'var' field or element of one; this subject is a temporary that nothing would see changed; bind it to a 'var' first, or drop 'mutates'
```

<!-- test: error.self-in-a-method-that-does-not-mutate-it -->
### `self` outside a `mutates self` method

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

union Slot
	port(p Port)
	closed

	function open()
		match self 'm'
			port(mutates p) then p.wait()
			closed then print("")
		end 'm'
	end 'open'
end 'Slot'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.self-in-a-method-that-does-not-mutate-it.maxon:37:9: 'self' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/match-mutates/error.self-in-a-method-that-does-not-mutate-it.maxon:37:25: 'self' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
```

<!-- test: error.a-frozen-subject -->
### A frozen value
A frozen value's contents are immutable and shared with its other owners.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open()
	let f = freeze(Host.port(Port.create()))
	match f 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/match-mutates/error.a-frozen-subject.maxon:34:8: 'mutates' lends a payload of 'f' to change, and it is the contents of a frozen value, which are immutable and shared with its other owners; match a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/match-mutates/error.a-frozen-subject.maxon:34:24: 'p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.the-subject-read-in-the-arm -->
### The subject read in the arm
While an arm that binds a payload with `mutates` runs, nothing but the binding may use the subject, a read included, also where the payload is a scalar.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	match h 'host'
		port(p) then print(h.label())
		count(mutates n) then print(h.label())
		closed then print(h.label())
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.the-subject-read-in-the-arm.maxon:34:31: 'h' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'h' cannot be used here; reach the payload through the binding, or use 'h' after the match
```

<!-- test: error.the-subject-replaced-in-the-arm -->
### The subject replaced in the arm

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	match h 'host'
		port(mutates p) then h = Host.closed
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.the-subject-replaced-in-the-arm.maxon:33:24: 'h' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'h' cannot be used here; reach the payload through the binding, or use 'h' after the match
```

<!-- test: error.the-subject-matched-again-in-the-arm -->
### A nested match on the subject

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	match h 'outer'
		port(mutates p) then print(match h 'inner'
			port(q) gives "port"
			count(n) gives "count"
			closed gives "closed"
		end 'inner')
		count(n) then print("{n}")
		closed then print("")
	end 'outer'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.the-subject-matched-again-in-the-arm.maxon:33:36: 'h' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'h' cannot be used here; reach the payload through the binding, or use 'h' after the match
```

<!-- test: error.self-called-while-a-field-of-it-is-lent -->
### A method of `self` while a field of it is lent
A call of a method of `self`, written bare or not, uses the whole receiver.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

type Rig
	export var host as Host
	export var spare as String

	static function create() returns Self
		return Self{host: Host.closed, spare: "spare"}
	end 'create'

	function peek() returns String
		return self.host.label()
	end 'peek'

	function open(mutates self)
		match self.host 'host'
			port(mutates p) then print(peek())
			count(mutates n) then print(self.peek())
			closed then print("")
		end 'host'
	end 'open'
end 'Rig'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.self-called-while-a-field-of-it-is-lent.maxon:45:31: 'self.host' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'self' cannot be used here; reach the payload through the binding, or use 'self' after the match
error E3186: specs/match-mutates/error.self-called-while-a-field-of-it-is-lent.maxon:46:32: 'self.host' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'self' cannot be used here; reach the payload through the binding, or use 'self' after the match
```

<!-- test: error.the-collection-of-a-lent-element-used-in-the-arm -->
### The collection of a lent element
A payload of an element lends the whole collection; the index is not lent.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

typealias Hosts = Array with Host

function open(mutates hosts Hosts, at ElementIndex)
	var i = at
	match try hosts.get(i) otherwise panic("no host") 'host'
		port(mutates p) then print("{hosts.count()}")
		count(mutates n) then i = 0
		closed then print("{i}")
	end 'host'
	for mutates h in hosts 'each'
		match h 'walked'
			port(mutates p) then print("{hosts.count()}")
			count(n) then print("{n}")
			closed then print("")
		end 'walked'
	end 'each'
	print("{i}")
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.the-collection-of-a-lent-element-used-in-the-arm.maxon:36:32: 'hosts' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'hosts' cannot be used here; reach the payload through the binding, or use 'hosts' after the match
error E3186: specs/match-mutates/error.the-collection-of-a-lent-element-used-in-the-arm.maxon:42:33: 'h' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'hosts' cannot be used here; reach the payload through the binding, or use 'hosts' after the match
```

<!-- test: error.a-closure-that-borrows-the-subject -->
### A function value that borrows the subject
A function value that lives over the match could read the subject while the arm changes it.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	var f = function() gives h.label()
	match h 'host'
		port(mutates p) then print(f())
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.a-closure-that-borrows-the-subject.maxon:34:8: 'h' is borrowed by 'f', which could read it while the arm changes a payload of it, so it cannot be lent to 'mutates' here; end the function value's scope before the match, or drop 'mutates'
```

<!-- test: error.a-closure-that-borrows-self -->
### A function value that borrows `self`
A borrow of `self` holds nothing, yet the function value could read it in the arm.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

type Rig
	export var host as Host

	static function create() returns Self
		return Self{host: Host.closed}
	end 'create'

	function open(mutates self)
		var f = function() gives self.host.label()
		match self.host 'host'
			port(mutates p) then print(f())
			count(n) then print("{n}")
			closed then print("")
		end 'host'
	end 'open'
end 'Rig'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.a-closure-that-borrows-self.maxon:41:9: 'self.host' is borrowed by 'f', which could read it while the arm changes a payload of it, so it cannot be lent to 'mutates' here; end the function value's scope before the match, or drop 'mutates'
```

<!-- test: error.a-lazy-argument-that-lends-a-payload -->
### A `lazy` argument that lends a payload
The argument of a `lazy` parameter only reads the caller's places.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function choose(lazy y Turns) returns Turns
	return y
end 'choose'

function open(mutates h Host)
	let chosen = choose(match h 'host'
		count(mutates n) gives bump(n)
		port(p) gives 0
		closed gives 0
	end 'host')
	print("{chosen}")
end 'open'

function bump(mutates n Turns) returns Turns
	n = 1
	return n
end 'bump'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3983: specs/match-mutates/error.a-lazy-argument-that-lends-a-payload.maxon:37:9: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one lends a payload to 'mutates'; bind the value with 'let' before the call and pass the name
error E3983: specs/match-mutates/error.a-lazy-argument-that-lends-a-payload.maxon:37:31: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one passes 'n' to the 'mutates' parameter 'n'; bind the value with 'let' before the call and pass the name
```

<!-- test: error.a-borrowed-result-read-in-the-arm -->
### A borrowed result bound before the match
A `let` bound to what the subject's collection lends reads it by another name.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

typealias Hosts = Array with Host

function show(h Host)
	print(h.label())
end 'show'

function open(mutates hosts Hosts)
	let first = try hosts.get(0) otherwise panic("no host")
	match try hosts.get(0) otherwise panic("no host") 'host'
		port(mutates p) then show(first)
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.a-borrowed-result-read-in-the-arm.maxon:40:29: 'hosts' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'first' cannot be used here; reach the payload through the binding, or use 'first' after the match
```

<!-- test: error.a-subject-lent-to-a-coroutine -->
### A coroutine that reads the subject

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function length(h Host) returns Turns
	print(h.label())
	return 1
end 'length'

function open(mutates h Host)
	let pr = async length(h)
	match h 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
	_ = await pr
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/match-mutates/error.a-subject-lent-to-a-coroutine.maxon:39:8: 'h' is lent to the coroutine of the `async` call at 37:11, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: error.a-payload-moved-out -->
### The payload moved out
The payload is the subject's: it is changed where it lies, never taken.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host) returns Port
	match h 'host'
		port(mutates p) then return p
		count(n) then return Port.create()
		closed then return Port.create()
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/match-mutates/error.a-payload-moved-out.maxon:33:31: 'p' is borrowed, not owned, so it cannot be moved into the return value; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrow-into-the-payload-used-after-it-is-replaced -->
### A borrow into the payload
What is lent from the payload is stale once the payload is replaced, as for the variable of a `for mutates`.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function nameOf(p Port) returns borrowed String
	return p.name
end 'nameOf'

function replace(mutates p Port)
	p = Port.create()
end 'replace'

function open(mutates h Host)
	match h 'host'
		port(mutates p) then swap(p)
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function swap(mutates p Port)
	let name = nameOf(p)
	replace(p)
	print(name)
end 'swap'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.a-borrow-into-the-payload-used-after-it-is-replaced.maxon:49:10: 'p' is lent to 'name', which is still used at line 50, so 'p' cannot be changed or moved here; copy what 'name' is bound to with '.clone()', or change it after the last use of 'name'
```

<!-- test: error.a-value-of-another-type-or-range -->
### A value the payload cannot hold
`p = v` is an assignment of the payload's type.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host, big Count)
	match h 'host'
		port(mutates p) then p = "a port"
		count(mutates n) then n = big
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/match-mutates/error.a-value-of-another-type-or-range.maxon:33:24: cannot assign a value of type 'String' to variable 'p', which holds 'Port'
```

<!-- test: error.the-marker-under-match-consumes -->
### `mutates` under `match consumes`
A consuming match owns each payload it binds, so there is nothing to lend.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(consumes h Host)
	match consumes h 'host'
		port(mutates p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3929: specs/match-mutates/error.the-marker-under-match-consumes.maxon:33:8: 'match consumes' takes its subject apart, so 'p' already owns its payload; drop 'mutates', and bind it to a 'var' to change it, or match without 'consumes' to change the payload in place
```

<!-- test: error.the-marker-before-a-discard -->
### `mutates _`
`mutates` stands before a name only, so `mutates _` is a syntax error.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	match h 'host'
		port(mutates _) then print("")
		count(n) then print("{n}")
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/match-mutates/error.the-marker-before-a-discard.maxon:33:16: Expected a name but got '_'
```

<!-- test: error.a-change-of-a-binding-without-the-marker -->
### A change through a binding that lacks the marker
Where the arm could bind the payload with `mutates`, the refusal says so.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host)
	match h 'host'
		port(p) then p.wait()
		count(n) then n = 1
		closed then print("")
	end 'host'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-change-of-a-binding-without-the-marker.maxon:33:16: 'p' cannot be changed because 'p' is bound without 'mutates', which only reads the payload; write 'mutates p' in the pattern to change the payload in place
error E2013: specs/match-mutates/error.a-change-of-a-binding-without-the-marker.maxon:34:17: 'n' cannot be changed because 'n' is bound without 'mutates', which only reads the payload; write 'mutates n' in the pattern to change the payload in place
```

<!-- test: error.a-change-of-a-binding-the-marker-would-not-allow -->
### A change where the marker would be refused too
The marker is not offered where the arm uses the subject, or the subject is no place to change.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var other as String

	static function create() returns Self
		return Self{name: "a name long enough to lie on the heap", other: "another"}
	end 'create'

	function wait(mutates self)
		self.name = "changed to another name on the heap"
	end 'wait'
end 'Port'

union Host
	port(p Port)
	count(n Turns)
	closed

	function label() returns String
		return match self 'm'
			port(p) gives p.name.clone()
			count(n) gives "{n}"
			closed gives "closed"
		end 'm'
	end 'label'
end 'Host'

function open(mutates h Host, k Host)
	match h 'used'
		port(p) then p.name = h.label()
		count(n) then print("{n}")
		closed then print("")
	end 'used'
	match k 'read-only'
		port(p) then p.wait()
		count(n) then print("{n}")
		closed then print("")
	end 'read-only'
end 'open'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-change-of-a-binding-the-marker-would-not-allow.maxon:33:16: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-of-a-binding-the-marker-would-not-allow.maxon:38:16: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-key-stored-through-a-binding-is-proven -->
### A table's key stored through a binding
A store through a `mutates` binding is a store into the subject, so a key stored into an owner of a table is proven, as through the variable of a `for mutates`.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

union Link
	to(k NodeKey)
	nowhere
end 'Link'

typealias Nodes = Table with (NodeKey, Count)

type Tree
	export var nodes as Nodes
	export var link as Link
end 'Tree'

function store(mutates t Tree, n Count)
	let k = try n as NodeKey otherwise 0
	match t.link 'm'
		to(mutates q) then q = k
		nowhere then print("")
	end 'm'
end 'store'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/match-mutates/error.a-key-stored-through-a-binding-is-proven.maxon:19:22: the assignment to 'q' stores 'k' in 't', which holds only keys of its table 't.nodes', and the range analysis does not know it is one here: a key is the table's where its push gave it, after a 'try t.nodes.check(k)' that leaves on a failure, and where it is read out of 't'; convert it with 'try t.nodes.check(k)'
```

<!-- test: error.a-function-that-stores-through-a-binding-is-given-no-owner-s-part -->
### A function that writes through a binding
A function whose only write is `p = v` in a marked arm writes the parameter or the receiver it matches, and one that gives a marked binding to such a function writes what it matches: its callers rely on both.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

union Link
	to(k NodeKey)
	nowhere
end 'Link'

typealias Nodes = Table with (NodeKey, Count)

type Tree
	export var nodes as Nodes
	export var link as Link
end 'Tree'

function retarget(mutates link Link, k NodeKey)
	match link 'm'
		to(mutates q) then q = k
		nowhere then print("")
	end 'm'
end 'retarget'

union Aim
	at(k NodeKey)
	off

	function point(mutates self, k NodeKey)
		match self 'm'
			at(mutates q) then q = k
			off then print("")
		end 'm'
	end 'point'
end 'Aim'

union Pair
	one(link Link)
	none
end 'Pair'

function deep(mutates pair Pair, k NodeKey)
	match pair 'm'
		one(mutates link) then retarget(link, k: k)
		none then print("")
	end 'm'
end 'deep'

type Forest
	export var nodes as Nodes
	export var link as Link
	export var aim as Aim
	export var pair as Pair
end 'Forest'

function giveParameter(mutates f Forest, k NodeKey)
	retarget(f.link, k: k)
end 'giveParameter'

function giveReceiver(mutates f Forest, k NodeKey)
	f.aim.point(k)
end 'giveReceiver'

function giveThroughABinding(mutates f Forest, k NodeKey)
	deep(f.pair, k: k)
end 'giveThroughABinding'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/match-mutates/error.a-function-that-stores-through-a-binding-is-given-no-owner-s-part.maxon:55:10: 'retarget(f.link, k: k)' gives 'f.link', a part of 'f' that holds keys of its table 'f.nodes', to 'retarget', which may store a key in it that no store into 'f' proves: pass 'f' itself, whose stores the range analysis proves, or change a copy and store it with 'set'
error E3057: specs/match-mutates/error.a-function-that-stores-through-a-binding-is-given-no-owner-s-part.maxon:59:13: 'f.aim.point(k)' gives 'f.aim', a part of 'f' that holds keys of its table 'f.nodes', to 'point', which may store a key in it that no store into 'f' proves: pass 'f' itself, whose stores the range analysis proves, or change a copy and store it with 'set'
error E3057: specs/match-mutates/error.a-function-that-stores-through-a-binding-is-given-no-owner-s-part.maxon:63:6: 'deep(f.pair, k: k)' gives 'f.pair', a part of 'f' that holds keys of its table 'f.nodes', to 'deep', which may store a key in it that no store into 'f' proves: pass 'f' itself, whose stores the range analysis proves, or change a copy and store it with 'set'
```
