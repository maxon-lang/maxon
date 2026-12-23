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

<!-- test: the-issue-program -->
### A method called on a payload, and two payloads of one case
A `mutates` binding is the payload itself: a method changes it, and another payload of the case stays readable beside it.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var opened as Turns

	static function create() returns Self
		return Self{opened: 0}
	end 'create'

	function wait(mutates self)
		self.opened = try self.opened + 1 otherwise panic("many waits")
	end 'wait'

	function add(mutates self, other Port)
		self.opened = try self.opened + other.opened otherwise panic("many waits")
	end 'add'
end 'Port'

union Host
	port(p Port)
	pair(a Port, b Port)
	closed

	function show()
		match self 'm'
			port(p) then print("port {p.opened}\n")
			pair(a, b) then print("pair {a.opened} {b.opened}\n")
			closed then print("closed\n")
		end 'm'
	end 'show'
end 'Host'

function step(mutates h Host) returns bool
	match h 'host'
		port(mutates p) then p.wait()
		pair(a, mutates b) then b.add(a)
		closed then return false
	end 'host'
	return true
end 'step'

function main() returns ExitCode
	var h = Host.port(Port.create())
	_ = step(h)
	_ = step(h)
	h.show()
	var first = Port.create()
	first.wait()
	var pair = Host.pair(first, b: Port.create())
	_ = step(pair)
	_ = step(pair)
	pair.show()
	var closed = Host.closed
	if not step(closed) then print("stopped\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
port 2
pair 1 2
stopped
```

<!-- test: every-payload-of-a-union-held-in-a-box -->
### Every payload kind of a union held in a box
For each payload, `p = value` replaces it, then a method or an operation changes it in place, then a call given it `mutates` replaces it, and the subject read after each shows the write.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var opened as Turns

	static function create(name String) returns Self
		return Self{name: name.clone(), opened: 0}
	end 'create'

	function wait(mutates self)
		self.opened = try self.opened + 1 otherwise panic("many waits")
	end 'wait'
end 'Port'

type Point
	export var x as Turns
	export var y as Turns

	static function at(x Turns) returns Self
		return Self{x: x, y: x}
	end 'at'

	function shift(mutates self)
		self.x = try self.x + 1 otherwise panic("far")
	end 'shift'
end 'Point'

typealias Words = Array with String

union Inner
	some(s String)
	nothing

	function extend(mutates self)
		match self 'm'
			some(mutates s) then s = "{s}, extended by a method of its own"
			nothing then print("nothing to extend\n")
		end 'm'
	end 'extend'

	function describe() returns String
		return match self 'm'
			some(s) gives s.clone()
			nothing gives "nothing"
		end 'm'
	end 'describe'
end 'Inner'

union Held
	count(n Turns, tag Turns)
	port(p Port, tag Turns)
	point(p Point, tag Turns)
	words(w Words, tag Turns)
	inner(i Inner, tag Turns)
	text(s String, tag Turns)
	empty

	function show()
		match self 'm'
			count(n, t) then print("count {n} {t}\n")
			port(p, t) then print("port {p.name} {p.opened} {t}\n")
			point(p, t) then print("point {p.x} {p.y} {t}\n")
			words(w, t) then print("words {w.joined(separator: ",")} {t}\n")
			inner(i, t) then print("inner {i.describe()} {t}\n")
			text(s, t) then print("text {s} {t}\n")
			empty then print("empty\n")
		end 'm'
	end 'show'
end 'Held'

function replace(mutates h Held)
	match h 'm'
		count(mutates n, _) then n = 10
		port(mutates p, _) then p = Port.create("the replacement port, long enough for the heap")
		point(mutates p, _) then p = Point.at(20)
		words(mutates w, _) then w = ["the replacement word, long enough for the heap"]
		inner(mutates i, _) then i = Inner.some("the replacement inner, long enough for the heap")
		text(mutates s, _) then s = "the replacement text, long enough for the heap"
		empty then print("")
	end 'm'
end 'replace'

function change(mutates h Held)
	match h 'm'
		count(mutates n, _) then n = try n + 1 otherwise panic("many")
		port(mutates p, _) then p.wait()
		point(mutates p, _) then p.shift()
		words(mutates w, _) then w.push("a pushed word, long enough for the heap")
		inner(mutates i, _) then i.extend()
		text(mutates s, _) then s = "{s}, appended to"
		empty then print("")
	end 'm'
end 'change'

function bump(mutates n Turns)
	n = try n + 100 otherwise panic("many")
end 'bump'

function renew(mutates p Port)
	p = Port.create("a port made by the callee, long enough for the heap")
	p.wait()
end 'renew'

function move(mutates p Point)
	p = Point.at(30)
	p.shift()
end 'move'

function refill(mutates w Words)
	w = ["a word made by the callee, long enough for the heap", "and another"]
end 'refill'

function reset(mutates i Inner)
	i = Inner.nothing
end 'reset'

function rename(mutates s String)
	s = "a text made by the callee, long enough for the heap"
end 'rename'

function byAddress(mutates h Held)
	match h 'm'
		count(mutates n, _) then bump(n)
		port(mutates p, _) then renew(p)
		point(mutates p, _) then move(p)
		words(mutates w, _) then refill(w)
		inner(mutates i, _) then reset(i)
		text(mutates s, _) then rename(s)
		empty then print("")
	end 'm'
end 'byAddress'

function exercise(consumes first Held)
	var h = first
	h.show()
	replace(h)
	h.show()
	change(h)
	h.show()
	byAddress(h)
	h.show()
end 'exercise'

function main() returns ExitCode
	exercise(Held.count(1, tag: 1))
	exercise(Held.port(Port.create("the first port, long enough for the heap"), tag: 2))
	exercise(Held.point(Point.at(2), tag: 3))
	exercise(Held.words(["the first word, long enough for the heap"], tag: 4))
	exercise(Held.inner(Inner.some("the first inner, long enough for the heap"), tag: 5))
	exercise(Held.text("the first text, long enough for the heap", tag: 6))
	exercise(Held.empty)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count 1 1
count 10 1
count 11 1
count 111 1
port the first port, long enough for the heap 0 2
port the replacement port, long enough for the heap 0 2
port the replacement port, long enough for the heap 1 2
port a port made by the callee, long enough for the heap 1 2
point 2 2 3
point 20 20 3
point 21 20 3
point 31 30 3
words the first word, long enough for the heap 4
words the replacement word, long enough for the heap 4
words the replacement word, long enough for the heap,a pushed word, long enough for the heap 4
words a word made by the callee, long enough for the heap,and another 4
inner the first inner, long enough for the heap 5
inner the replacement inner, long enough for the heap 5
inner the replacement inner, long enough for the heap, extended by a method of its own 5
inner nothing 5
text the first text, long enough for the heap 6
text the replacement text, long enough for the heap 6
text the replacement text, long enough for the heap, appended to 6
text a text made by the callee, long enough for the heap 6
empty
empty
empty
empty
```

<!-- test: a-union-held-as-its-payload -->
### A union held as its payload
A union of one payload case and one case without is held as the payload, with a spare value of it for the other case: a number, a record, a record held in place, an array and a `String`.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var opened as Turns

	static function create(name String) returns Self
		return Self{name: name.clone(), opened: 0}
	end 'create'

	function wait(mutates self)
		self.opened = try self.opened + 1 otherwise panic("many waits")
	end 'wait'
end 'Port'

type Point
	export var x as Turns

	static function at(x Turns) returns Self
		return Self{x: x}
	end 'at'

	function shift(mutates self)
		self.x = try self.x + 1 otherwise panic("far")
	end 'shift'
end 'Point'

typealias Words = Array with String

union MaybeTurns
	some(n Turns)
	none
end 'MaybeTurns'

union MaybePort
	some(p Port)
	none
end 'MaybePort'

union MaybePoint
	some(p Point)
	none
end 'MaybePoint'

union MaybeWords
	some(w Words)
	none
end 'MaybeWords'

union MaybeText
	some(s String)
	none
end 'MaybeText'

function bump(mutates n Turns)
	n = try n + 100 otherwise panic("many")
end 'bump'

function renew(mutates p Port)
	p = Port.create("a port made by the callee, long enough for the heap")
	p.wait()
end 'renew'

function move(mutates p Point)
	p = Point.at(30)
	p.shift()
end 'move'

function refill(mutates w Words)
	w = ["a word made by the callee, long enough for the heap", "and another"]
end 'refill'

function rename(mutates s String)
	s = "a text made by the callee, long enough for the heap"
end 'rename'

function showTurns(m MaybeTurns)
	match m 'm'
		some(n) then print("turns {n}\n")
		none then print("no turns\n")
	end 'm'
end 'showTurns'

function showPort(m MaybePort)
	match m 'm'
		some(p) then print("port {p.name} {p.opened}\n")
		none then print("no port\n")
	end 'm'
end 'showPort'

function showPoint(m MaybePoint)
	match m 'm'
		some(p) then print("point {p.x}\n")
		none then print("no point\n")
	end 'm'
end 'showPoint'

function showWords(m MaybeWords)
	match m 'm'
		some(w) then print("words {w.joined(separator: ",")}\n")
		none then print("no words\n")
	end 'm'
end 'showWords'

function showText(m MaybeText)
	match m 'm'
		some(s) then print("text {s}\n")
		none then print("no text\n")
	end 'm'
end 'showText'

function turns()
	var m = MaybeTurns.some(1)
	match m 'replace'
		some(mutates n) then n = 0
		none then print("")
	end 'replace'
	showTurns(m)
	match m 'byAddress'
		some(mutates n) then bump(n)
		none then print("")
	end 'byAddress'
	showTurns(m)
end 'turns'

function ports()
	var m = MaybePort.some(Port.create("the first port, long enough for the heap"))
	match m 'replace'
		some(mutates p) then p = Port.create("the replacement port, long enough for the heap")
		none then print("")
	end 'replace'
	showPort(m)
	match m 'method'
		some(mutates p) then p.wait()
		none then print("")
	end 'method'
	showPort(m)
	match m 'byAddress'
		some(mutates p) then renew(p)
		none then print("")
	end 'byAddress'
	showPort(m)
end 'ports'

function points()
	var m = MaybePoint.some(Point.at(1))
	match m 'replace'
		some(mutates p) then p = Point.at(20)
		none then print("")
	end 'replace'
	showPoint(m)
	match m 'method'
		some(mutates p) then p.shift()
		none then print("")
	end 'method'
	showPoint(m)
	match m 'byAddress'
		some(mutates p) then move(p)
		none then print("")
	end 'byAddress'
	showPoint(m)
end 'points'

function words()
	var m = MaybeWords.some(["the first word, long enough for the heap"])
	match m 'replace'
		some(mutates w) then w = ["the replacement word, long enough for the heap"]
		none then print("")
	end 'replace'
	showWords(m)
	match m 'method'
		some(mutates w) then w.push("a pushed word, long enough for the heap")
		none then print("")
	end 'method'
	showWords(m)
	match m 'byAddress'
		some(mutates w) then refill(w)
		none then print("")
	end 'byAddress'
	showWords(m)
end 'words'

function texts()
	var m = MaybeText.some("the first text, long enough for the heap")
	match m 'replace'
		some(mutates s) then s = "the replacement text, long enough for the heap"
		none then print("")
	end 'replace'
	showText(m)
	match m 'append'
		some(mutates s) then s = "{s}, appended to"
		none then print("")
	end 'append'
	showText(m)
	match m 'byAddress'
		some(mutates s) then rename(s)
		none then print("")
	end 'byAddress'
	showText(m)
end 'texts'

function main() returns ExitCode
	turns()
	ports()
	points()
	words()
	texts()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
turns 0
turns 100
port the replacement port, long enough for the heap 0
port the replacement port, long enough for the heap 1
port a port made by the callee, long enough for the heap 1
point 20
point 21
point 31
words the replacement word, long enough for the heap
words the replacement word, long enough for the heap,a pushed word, long enough for the heap
words a word made by the callee, long enough for the heap,and another
text the replacement text, long enough for the heap
text the replacement text, long enough for the heap, appended to
text a text made by the callee, long enough for the heap
```

<!-- test: a-union-held-as-a-tagged-word -->
### A union held as a tagged word
Where every case carries nothing or one box, the union is one word, which a write through a binding makes again of the case and the new payload.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var opened as Turns

	static function create(name String) returns Self
		return Self{name: name.clone(), opened: 0}
	end 'create'

	function wait(mutates self)
		self.opened = try self.opened + 1 otherwise panic("many waits")
	end 'wait'
end 'Port'

type Point
	export var x as Turns

	static function at(x Turns) returns Self
		return Self{x: x}
	end 'at'

	function shift(mutates self)
		self.x = try self.x + 1 otherwise panic("far")
	end 'shift'
end 'Point'

typealias Words = Array with String

union Held
	port(p Port)
	spare(p Port)
	point(p Point)
	words(w Words)
	none

	function show()
		match self 'm'
			port(p) then print("port {p.name} {p.opened}\n")
			spare(p) then print("spare {p.name} {p.opened}\n")
			point(p) then print("point {p.x}\n")
			words(w) then print("words {w.joined(separator: ",")}\n")
			none then print("none\n")
		end 'm'
	end 'show'
end 'Held'

function replace(mutates h Held)
	match h 'm'
		port(mutates p) then p = Port.create("the replacement port, long enough for the heap")
		spare(mutates p) then p = Port.create("the replacement spare, long enough for the heap")
		point(mutates p) then p = Point.at(20)
		words(mutates w) then w = ["the replacement word, long enough for the heap"]
		none then print("")
	end 'm'
end 'replace'

function change(mutates h Held)
	match h 'm'
		port(mutates p) then p.wait()
		spare(mutates p) then p.wait()
		point(mutates p) then p.shift()
		words(mutates w) then w.push("a pushed word, long enough for the heap")
		none then print("")
	end 'm'
end 'change'

function renew(mutates p Port)
	p = Port.create("a port made by the callee, long enough for the heap")
	p.wait()
end 'renew'

function move(mutates p Point)
	p = Point.at(30)
	p.shift()
end 'move'

function refill(mutates w Words)
	w = ["a word made by the callee, long enough for the heap", "and another"]
end 'refill'

function byAddress(mutates h Held)
	match h 'm'
		port(mutates p) then renew(p)
		spare(mutates p) then renew(p)
		point(mutates p) then move(p)
		words(mutates w) then refill(w)
		none then print("")
	end 'm'
end 'byAddress'

function exercise(consumes first Held)
	var h = first
	h.show()
	replace(h)
	h.show()
	change(h)
	h.show()
	byAddress(h)
	h.show()
end 'exercise'

function main() returns ExitCode
	exercise(Held.port(Port.create("the first port, long enough for the heap")))
	exercise(Held.spare(Port.create("the first spare, long enough for the heap")))
	exercise(Held.point(Point.at(1)))
	exercise(Held.words(["the first word, long enough for the heap"]))
	exercise(Held.none)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
port the first port, long enough for the heap 0
port the replacement port, long enough for the heap 0
port the replacement port, long enough for the heap 1
port a port made by the callee, long enough for the heap 1
spare the first spare, long enough for the heap 0
spare the replacement spare, long enough for the heap 0
spare the replacement spare, long enough for the heap 1
spare a port made by the callee, long enough for the heap 1
point 1
point 20
point 21
point 31
words the first word, long enough for the heap
words the replacement word, long enough for the heap
words the replacement word, long enough for the heap,a pushed word, long enough for the heap
words a word made by the callee, long enough for the heap,and another
none
none
none
none
```

<!-- test: an-element-of-an-array-of-bytes -->
### A union that is a byte of an array
An array packs a union of a byte-sized payload, which the arm changes in a word of its own that is stored back, also when a callee throws after writing.

```maxon
enum Color
	red
	green
	blue
end 'Color'

union Flag
	on(b bool)
	off
end 'Flag'

union Mark
	at(c Color)
	unset
end 'Mark'

typealias Flags = Array with Flag

typealias Marks = Array with Mark

enum Stop implements Error
	now
end 'Stop'

function flip(mutates b bool)
	b = not b
end 'flip'

function paint(mutates c Color) throws Stop
	c = Color.blue
	throw Stop.now
end 'paint'

function showFlags(flags Flags)
	for f in flags 'each'
		match f 'm'
			on(b) then print("on {b} ")
			off then print("off ")
		end 'm'
	end 'each'
	print("\n")
end 'showFlags'

function showMarks(marks Marks)
	for mark in marks 'each'
		match mark 'm'
			at(c) then print("at {c} ")
			unset then print("unset ")
		end 'm'
	end 'each'
	print("\n")
end 'showMarks'

function main() returns ExitCode
	var flags = [Flag.on(true), Flag.off, Flag.on(false)]
	var marks = [Mark.at(Color.red), Mark.unset, Mark.at(Color.green)]
	match try flags.get(0) otherwise panic("no flag") 'replace'
		on(mutates b) then b = false
		off then print("")
	end 'replace'
	match try flags.get(2) otherwise panic("no flag") 'byAddress'
		on(mutates b) then flip(b)
		off then print("")
	end 'byAddress'
	showFlags(flags)
	match try marks.get(0) otherwise panic("no mark") 'replace'
		at(mutates c) then c = Color.green
		unset then print("")
	end 'replace'
	match try marks.get(2) otherwise panic("no mark") 'throwing'
		at(mutates c) then try paint(c) otherwise ignore
		unset then print("")
	end 'throwing'
	showMarks(marks)
	for mutates f in flags 'walk'
		match f 'm'
			on(mutates b) then flip(b)
			off then f = Flag.on(true)
		end 'm'
	end 'walk'
	showFlags(flags)
	for mutates mark in marks 'walkMarks'
		match mark 'm'
			at(mutates c) then c = Color.red
			unset then print("")
		end 'm'
	end 'walkMarks'
	showMarks(marks)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
on false off on true 
at green unset at blue 
on true on true on false 
at red unset at red 
```

<!-- test: every-kind-of-subject -->
### Every kind of subject
A local, a `mutates` parameter, a field, a field named bare in a method, `self`, an element, and the elements that a `for mutates` and a `parallel` loop lend.

```maxon
typealias Turns = int(0 to 1000)

union Value
	count(n Turns)
	text(s String)
	none

	function show(tag String)
		match self 'm'
			count(n) then print("{tag}: count {n}\n")
			text(s) then print("{tag}: text {s}\n")
			none then print("{tag}: none\n")
		end 'm'
	end 'show'

	function bump(mutates self)
		match self 'm'
			count(mutates n) then n = try n + 1 otherwise panic("many")
			text(mutates s) then s = "{s}!"
			none then print("")
		end 'm'
	end 'bump'
end 'Value'

union Name
	given(s String)
	unknown

	function show(tag String)
		match self 'm'
			given(s) then print("{tag}: {s}\n")
			unknown then print("{tag}: unknown\n")
		end 'm'
	end 'show'

	function extend(mutates self)
		match self 'm'
			given(mutates s) then s = "{s}, and more that is long enough for the heap"
			unknown then print("")
		end 'm'
	end 'extend'
end 'Name'

typealias Values = Array with Value

typealias Names = Array with Name

type Rig
	export var value as Value
	export var name as Name
	export var spare as String

	static function create() returns Self
		return Self{value: Value.text("a rig's text, long enough for the heap"), name: Name.given("a rig's name, long enough for the heap"), spare: "a spare"}
	end 'create'

	function tick(mutates self)
		match value 'bare'
			text(mutates s) then s = "{s}, ticked with {self.spare}"
			count(n) then print("{n}\n")
			none then print("")
		end 'bare'
		match name 'bareName'
			given(mutates s) then s = "{s}, ticked"
			unknown then print("")
		end 'bareName'
		self.name.extend()
	end 'tick'
end 'Rig'

function change(mutates v Value, mutates n Name)
	match v 'm'
		count(mutates c) then c = 7
		text(mutates s) then s = "{s}, changed through a parameter"
		none then print("")
	end 'm'
	match n 'name'
		given(mutates s) then s = "{s}, changed through a parameter"
		unknown then print("")
	end 'name'
end 'change'

function local()
	var v = Value.count(1)
	v.bump()
	v.show("local")
	var t = Value.text("a text that is long enough to lie on the heap")
	t.bump()
	t.show("local")
	var n = Name.given("a name that is long enough to lie on the heap")
	n.extend()
	n.show("local")
	change(v, n: n)
	v.show("parameter")
	n.show("parameter")
end 'local'

function fields()
	var rig = Rig.create()
	rig.tick()
	rig.value.show("bare field")
	rig.name.show("bare field")
	match rig.value 'field'
		text(mutates s) then s = "{s}, and {rig.spare}"
		count(n) then print("{n}\n")
		none then print("")
	end 'field'
	rig.value.show("field")
	rig.value.bump()
	rig.value.show("field receiver")
	change(rig.value, n: rig.name)
	rig.value.show("field argument")
	rig.name.show("field argument")
end 'fields'

function elements()
	var values = [Value.count(1), Value.text("an element's text, long enough for the heap")]
	var names = [Name.given("an element's name, long enough for the heap")]
	match try values.get(1) otherwise panic("no value") 'element'
		text(mutates s) then s = "{s}, changed where it lies"
		count(n) then print("{n}\n")
		none then print("")
	end 'element'
	match try names.get(0) otherwise panic("no name") 'name'
		given(mutates s) then s = "{s}, changed where it lies"
		unknown then print("")
	end 'name'
	(try values.get(0) otherwise panic("no value")).bump()
	(try names.get(0) otherwise panic("no name")).extend()
	change(try values.get(0) otherwise panic("no value"), n: try names.get(0) otherwise panic("no name"))
	for v in values 'show'
		v.show("element")
	end 'show'
	for n in names 'showNames'
		n.show("element")
	end 'showNames'
	for mutates v in values 'each'
		match v 'm'
			count(mutates n) then n = try n * 2 otherwise panic("many")
			text(mutates s) then s = "{s}, in a loop"
			none then print("")
		end 'm'
	end 'each'
	for mutates n in names 'eachName'
		n.extend()
	end 'eachName'
	parallel v in values 'p'
		match v 'm'
			count(mutates n) then n = try n + 1 otherwise panic("many")
			text(mutates s) then s = "{s}, in parallel"
			none then print("")
		end 'm'
	end 'p'
	parallel n in names 'pn'
		n.extend()
	end 'pn'
	for v in values 'showLooped'
		v.show("looped")
	end 'showLooped'
	for n in names 'showLoopedNames'
		n.show("looped")
	end 'showLoopedNames'
end 'elements'

function main() returns ExitCode
	local()
	fields()
	elements()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
local: count 2
local: text a text that is long enough to lie on the heap!
local: a name that is long enough to lie on the heap, and more that is long enough for the heap
parameter: count 7
parameter: a name that is long enough to lie on the heap, and more that is long enough for the heap, changed through a parameter
bare field: text a rig's text, long enough for the heap, ticked with a spare
bare field: a rig's name, long enough for the heap, ticked, and more that is long enough for the heap
field: text a rig's text, long enough for the heap, ticked with a spare, and a spare
field receiver: text a rig's text, long enough for the heap, ticked with a spare, and a spare!
field argument: text a rig's text, long enough for the heap, ticked with a spare, and a spare!, changed through a parameter
field argument: a rig's name, long enough for the heap, ticked, and more that is long enough for the heap, changed through a parameter
element: count 7
element: text an element's text, long enough for the heap, changed where it lies
element: an element's name, long enough for the heap, changed where it lies, and more that is long enough for the heap, changed through a parameter
looped: count 15
looped: text an element's text, long enough for the heap, changed where it lies, in a loop, in parallel
looped: an element's name, long enough for the heap, changed where it lies, and more that is long enough for the heap, changed through a parameter, and more that is long enough for the heap, and more that is long enough for the heap
```

<!-- test: a-union-in-a-record-held-in-place -->
### A union in a record held in place
The words of the union lie among the record's, in a local, in an element of an array and in a variable that a closure changes.

```maxon
typealias Turns = int(0 to 1000)

union Maybe
	some(n Turns)
	none

	function bump(mutates self)
		match self 'm'
			some(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("")
		end 'm'
	end 'bump'
end 'Maybe'

type Cell
	export var value as Maybe
	export var count as Turns

	static function holding(n Turns) returns Self
		return Self{value: Maybe.some(n), count: 0}
	end 'holding'
end 'Cell'

typealias Cells = Array with Cell

typealias Maybes = Array with Maybe

typealias Step = function() returns Turns mutates captures

function raise(mutates n Turns) returns Turns
	n = try n + 100 otherwise panic("many")
	return n
end 'raise'

function fill(mutates c Cell)
	match c.value 'v'
		some(mutates n) then n = 50
		none then print("")
	end 'v'
end 'fill'

function run(mutates s Step) returns Turns
	return s()
end 'run'

function show(m Maybe)
	match m 'm'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'm'
end 'show'

function main() returns ExitCode
	var cell = Cell.holding(1)
	match cell.value 'local'
		some(mutates n) then n = 2
		none then print("")
	end 'local'
	show(cell.value)
	fill(cell)
	show(cell.value)
	cell.value.bump()
	show(cell.value)
	var cells = [cell.clone(), Cell.holding(10)]
	match (try cells.get(1) otherwise panic("no cell")).value 'element'
		some(mutates n) then n = 11
		none then print("")
	end 'element'
	match (try cells.get(1) otherwise panic("no cell")).value 'elementCall'
		some(mutates n) then _ = raise(n)
		none then print("")
	end 'elementCall'
	(try cells.get(0) otherwise panic("no cell")).value.bump()
	for each in cells 'showCells'
		show(each.value)
	end 'showCells'
	var values = [Maybe.some(3), Maybe.none]
	for mutates v in values 'each'
		match v 'v'
			some(mutates n) then _ = raise(n)
			none then v = Maybe.some(4)
		end 'v'
	end 'each'
	for v in values 'shown'
		show(v)
	end 'shown'
	var captured = Maybe.some(5)
	var step = (function() gives match captured 'c'
		some(mutates n) gives raise(n)
		none gives 0 as Turns
	end 'c') as Step
	print("{run(step)} {run(step)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
50
51
52
111
103
4
105 205
```

<!-- test: a-subject-found-once -->
### The subject is found once
The call that gives the index runs once, and the write lands in the element the match found, although the arm assigns the index.

```maxon
typealias Turns = int(0 to 1000)

union Value
	count(n Turns)
	text(s String)
end 'Value'

typealias Values = Array with Value

type Rig
	export var values as Values
	export var asked as Turns

	static function create() returns Self
		return Self{values: [Value.text("the first, long enough for the heap"), Value.count(2), Value.count(3)], asked: 0}
	end 'create'
end 'Rig'

type Shelf
	export var rig as Rig
	export var gets as Turns

	static function create() returns Self
		return Self{rig: Rig.create(), gets: 0}
	end 'create'
end 'Shelf'

function index(mutates asked Turns, at ElementIndex) returns ElementIndex
	asked = try asked + 1 otherwise panic("many")
	print("index asked\n")
	return at
end 'index'

function advance(mutates n Turns, at ElementIndex) returns ElementIndex
	n = 100
	return try at + 1 otherwise panic("far")
end 'advance'

function show(values Values)
	for v in values 'each'
		match v 'm'
			count(n) then print("count {n}\n")
			text(s) then print("text {s}\n")
		end 'm'
	end 'each'
end 'show'

function main() returns ExitCode
	var shelf = Shelf.create()
	var i = 0 as ElementIndex
	match try shelf.rig.values.get(index(shelf.gets, at: i)) otherwise panic("no value") 'first'
		text(mutates s) then s = "{s}, found once"
		count(n) then print("{n}\n")
	end 'first'
	i = 1
	match try shelf.rig.values.get(index(shelf.gets, at: i)) otherwise panic("no value") 'moved'
		count(mutates n) then i = advance(n, at: i)
		text(s) then print("{s}\n")
	end 'moved'
	match try shelf.rig.values.get(i) otherwise panic("no value") 'after'
		count(mutates n) then n = try n + 1 otherwise panic("many")
		text(s) then print("{s}\n")
	end 'after'
	print("asked {shelf.gets} i {i}\n")
	show(shelf.rig.values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
index asked
index asked
asked 2 i 2
text the first, long enough for the heap, found once
count 100
count 4
```

<!-- test: leaving-the-arm-after-a-write -->
### Leaving the arm after a write
A write is complete when it is made: a callee that writes and then throws, a `return`, a `break` and a `throw` after a write leave the subject as written.

```maxon
typealias Turns = int(0 to 1000)

enum Stop implements Error
	now
end 'Stop'

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Boxed
	count(n Turns)
	text(s String)
	none
end 'Boxed'

union Text
	text(s String)
	none
end 'Text'

union Held
	port(p Port)
	spare(p Port)
	none
end 'Held'

union Maybe
	some(n Turns)
	none
end 'Maybe'

function failText(mutates s String) throws Stop
	s = "written before the throw, long enough for the heap"
	throw Stop.now
end 'failText'

function failPort(mutates p Port) throws Stop
	p = Port.create("a port written before the throw, long enough for the heap")
	throw Stop.now
end 'failPort'

function failTurns(mutates n Turns) throws Stop
	n = 9
	throw Stop.now
end 'failTurns'

function throwBoxed(mutates v Boxed) throws Stop
	match v 'm'
		count(n) then print("{n}\n")
		text(mutates s) then try failText(s)
		none then print("")
	end 'm'
end 'throwBoxed'

function throwText(mutates v Text) throws Stop
	match v 'm'
		text(mutates s) then try failText(s)
		none then print("")
	end 'm'
end 'throwText'

function throwHeld(mutates v Held) throws Stop
	match v 'm'
		port(mutates p) then try failPort(p)
		spare(mutates p) then p = Port.create("a spare written in the arm, long enough for the heap") and fallthrough
		none then throw Stop.now
	end 'm'
end 'throwHeld'

function throwMaybe(mutates v Maybe) throws Stop
	match v 'm'
		some(mutates n) then try failTurns(n)
		none then print("")
	end 'm'
end 'throwMaybe'

function returnText(mutates v Text) returns Turns
	match v 'm'
		text(mutates s) then s = "written before the return, long enough for the heap" and fallthrough
		none then return 1
	end 'm'
end 'returnText'

function returnPort(mutates v Held) returns Turns
	match v 'm'
		port(mutates p) then p = Port.create("a port written before the return, long enough for the heap") and fallthrough
		none then return 2
		spare(mutates p) then return renamed(p)
	end 'm'
end 'returnPort'

function renamed(mutates p Port) returns Turns
	p = Port.create("a spare written by the returned call, long enough for the heap")
	return 3
end 'renamed'

function showBoxed(v Boxed)
	match v 'm'
		count(n) then print("{n}\n")
		text(s) then print("{s}\n")
		none then print("none\n")
	end 'm'
end 'showBoxed'

function showText(v Text)
	match v 'm'
		text(s) then print("{s}\n")
		none then print("none\n")
	end 'm'
end 'showText'

function showHeld(v Held)
	match v 'm'
		port(p) then print("{p.name}\n")
		spare(p) then print("{p.name}\n")
		none then print("none\n")
	end 'm'
end 'showHeld'

function main() returns ExitCode
	var b = Boxed.text("before, long enough for the heap")
	try throwBoxed(b) otherwise ignore
	showBoxed(b)
	var t = Text.text("before, long enough for the heap")
	try throwText(t) otherwise ignore
	showText(t)
	print("{returnText(t)}\n")
	showText(t)
	var h = Held.port(Port.create("before, long enough for the heap"))
	try throwHeld(h) otherwise ignore
	showHeld(h)
	print("{returnPort(h)}\n")
	showHeld(h)
	var s = Held.spare(Port.create("before, long enough for the heap"))
	try throwHeld(s) otherwise ignore
	showHeld(s)
	var m = Maybe.some(1)
	try throwMaybe(m) otherwise ignore
	match m 'show'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'show'
	var i = 0 as Turns
	while i < 3 'l'
		var c = Text.text("pass, long enough for the heap")
		if i == 1 then c = Text.none
		match c 'c'
			text(mutates x) then x = "{x} {i}"
			none then break 'l'
		end 'c'
		showText(c)
		i = i + 1
	end 'l'
	var j = 0 as Turns
	while j < 5 'k'
		var c = Held.port(Port.create("broken out of, long enough for the heap"))
		if j == 1 then c = Held.spare(Port.create("a spare broken out of, long enough for the heap"))
		j = j + 1
		match c 'c'
			port(mutates p) then p = Port.create("written before the continue, long enough for the heap")
			spare(mutates p) then p = Port.create("written before the break, long enough for the heap") and fallthrough
			none then break 'k'
		end 'c'
		showHeld(c)
	end 'k'
	print("out of the loop at {j}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
written before the throw, long enough for the heap
written before the throw, long enough for the heap
1
written before the return, long enough for the heap
a port written before the throw, long enough for the heap
2
a port written before the return, long enough for the heap
a spare written in the arm, long enough for the heap
9
pass, long enough for the heap 0
written before the continue, long enough for the heap
out of the loop at 2
```

<!-- test: a-later-argument-that-fails -->
### A later argument that fails
A call that never runs, because an argument after the lent payload failed, leaves the payload where it was.

```maxon
typealias Turns = int(0 to 1000)

enum Stop implements Error
	now
end 'Stop'

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Tag
	a(p Port)
	b(p Port)
	none
end 'Tag'

union Maybe
	some(n Turns)
	none
end 'Maybe'

function fail() returns Turns throws Stop
	throw Stop.now
end 'fail'

function both(mutates p Port, n Turns)
	p = Port.create("never reached {n}")
end 'both'

function count(mutates n Turns, other Turns)
	n = other
end 'count'

function change(mutates t Tag, mutates m Maybe) throws Stop
	match t 'm'
		a(mutates p) then both(p, n: try fail())
		b(mutates p) then print("b\n")
		none then print("")
	end 'm'
end 'change'

function changeCount(mutates m Maybe) throws Stop
	match m 'm'
		some(mutates n) then count(n, other: try fail())
		none then print("")
	end 'm'
end 'changeCount'

function main() returns ExitCode
	var t = Tag.a(Port.create("kept when a later argument fails, long enough for the heap"))
	var m = Maybe.some(3)
	try change(t, m: m) otherwise ignore
	try changeCount(m) otherwise ignore
	match t 'show'
		a(p) then print("{p.name}\n")
		b(p) then print("{p.name}\n")
		none then print("none\n")
	end 'show'
	match m 'showM'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'showM'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
kept when a later argument fails, long enough for the heap
3
```

<!-- test: two-payloads-of-an-arm-and-arms-that-give-values -->
### Two payloads of one arm, `await`, and arms that give values
Two marked payloads are two places, a marked one stands beside an unmarked one, and the arm may await, give a value, fall through or run in a loop.

```maxon
typealias Turns = int(0 to 1000)

union Pair
	two(a String, b String)
	counts(low Turns, high Turns)
	none

	function show()
		match self 'm'
			two(a, b) then print("two {a} / {b}\n")
			counts(low, high) then print("counts {low} {high}\n")
			none then print("none\n")
		end 'm'
	end 'show'
end 'Pair'

union Slot uses T
	full(value T)
	empty
end 'Slot'

typealias TextSlot = Slot with String

typealias TurnSlot = Slot with Turns

function swapInto(mutates a String, mutates b String)
	let was = exchange(a, value: b.clone())
	b = was
end 'swapInto'

function order(mutates low Turns, mutates high Turns)
	if high < low 'swap'
		let was = low
		low = high
		high = was
	end 'swap'
end 'order'

function slow(n Turns) returns Turns
	return n
end 'slow'

function fill(mutates s Slot with T, consumes value T) uses T where T implements Droppable
	var held = value
	match s 'm'
		full(mutates v) then held = exchange(v, value: held)
		empty then print("empty\n")
	end 'm'
end 'fill'

function lengthen(mutates s String) returns Turns
	s = "{s}, made longer"
	return 1
end 'lengthen'

function twoPayloads()
	var p = Pair.two("left, long enough for the heap", b: "right, long enough for the heap")
	match p 'both'
		two(mutates a, mutates b) then swapInto(a, b: b)
		counts(mutates low, mutates high) then order(low, high: high)
		none then print("")
	end 'both'
	p.show()
	match p 'mixed'
		two(a, mutates b) then b = "{a} and {b}"
		counts(low, mutates high) then high = low
		none then print("")
	end 'mixed'
	p.show()
	var c = Pair.counts(9, high: 2)
	match c 'both'
		two(mutates a, mutates b) then swapInto(a, b: b)
		counts(mutates low, mutates high) then order(low, high: high)
		none then print("")
	end 'both'
	c.show()
end 'twoPayloads'

function expressions()
	var turns = TurnSlot.full(2)
	match turns 't'
		full(mutates n) then n = await async slow(9)
		empty then print("")
	end 't'
	let doubled = match turns 't'
		full(mutates n) gives bumped(n)
		empty gives 0 as Turns
	end 't'
	print("{doubled}\n")
	var text = TextSlot.full("a first text long enough for the heap")
	let grown = match text 'm'
		full(mutates s) gives lengthen(s)
		empty gives 0 as Turns
	end 'm'
	print("{grown}\n")
	match text 'show'
		full(s) then print("{s}\n")
		empty then print("empty\n")
	end 'show'
	fill(text, value: "the filled text, long enough for the heap")
	match text 'show'
		full(s) then print("{s}\n")
		empty then print("empty\n")
	end 'show'
	match turns 'show'
		full(n) then print("{n}\n")
		empty then print("empty\n")
	end 'show'
end 'expressions'

function bumped(mutates n Turns) returns Turns
	n = try n + 1 otherwise panic("many")
	return try n * 2 otherwise panic("many")
end 'bumped'

function falling(mutates p Pair)
	match p 'm'
		two(mutates a, _) then a = "{a}, then fallen through" and fallthrough
		counts(_, _) then print("counts arm\n")
		none then print("none arm\n")
	end 'm'
	p.show()
end 'falling'

function looping()
	var t = TextSlot.full("looped")
	for i in 0 upto 4 'i'
		match t 'm'
			full(mutates s) then s = "{s} {i}"
			empty then print("")
		end 'm'
	end 'i'
	match t 'show'
		full(s) then print("{s}\n")
		empty then print("empty\n")
	end 'show'
end 'looping'

function main() returns ExitCode
	twoPayloads()
	expressions()
	var p = Pair.two("falls, long enough for the heap", b: "b")
	falling(p)
	looping()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
two right, long enough for the heap / left, long enough for the heap
two right, long enough for the heap / right, long enough for the heap and left, long enough for the heap
counts 2 9
20
1
a first text long enough for the heap, made longer
the filled text, long enough for the heap
10
counts arm
two falls, long enough for the heap, then fallen through / b
looped 0 1 2 3
```

<!-- test: a-union-inside-a-union -->
### A union inside a union
The inner union is held in each form inside the outer one: a write through the inner binding, and an inner value that becomes its case without a payload, leave the outer case as it was.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Nulled
	port(p Port)
	nothing
end 'Nulled'

union Tagged
	port(p Port)
	other(p Port)
	nothing
end 'Tagged'

union Niched
	count(n Turns)
	nothing
end 'Niched'

union Texted
	text(s String)
	nothing
end 'Texted'

union Outer
	nulled(u Nulled)
	tagged(u Tagged)
	niched(u Niched)
	texted(u Texted)
	nothing

	function show()
		match self 'm'
			nulled(u) then showNulled(u)
			tagged(u) then showTagged(u)
			niched(u) then showNiched(u)
			texted(u) then showTexted(u)
			nothing then print("outer nothing\n")
		end 'm'
	end 'show'
end 'Outer'

union One
	wrap(u Texted)
	empty

	function show()
		match self 'm'
			wrap(u) then showTexted(u)
			empty then print("outer empty\n")
		end 'm'
	end 'show'
end 'One'

function showNulled(u Nulled)
	match u 'm'
		port(p) then print("nulled port {p.name}\n")
		nothing then print("nulled nothing\n")
	end 'm'
end 'showNulled'

function showTagged(u Tagged)
	match u 'm'
		port(p) then print("tagged port {p.name}\n")
		other(p) then print("tagged other {p.name}\n")
		nothing then print("tagged nothing\n")
	end 'm'
end 'showTagged'

function showNiched(u Niched)
	match u 'm'
		count(n) then print("niched count {n}\n")
		nothing then print("niched nothing\n")
	end 'm'
end 'showNiched'

function showTexted(u Texted)
	match u 'm'
		text(s) then print("texted {s}\n")
		nothing then print("texted nothing\n")
	end 'm'
end 'showTexted'

function write(mutates o Outer)
	match o 'm'
		nulled(mutates u) then writeNulled(u)
		tagged(mutates u) then writeTagged(u)
		niched(mutates u) then writeNiched(u)
		texted(mutates u) then writeTexted(u)
		nothing then print("")
	end 'm'
end 'write'

function writeNulled(mutates u Nulled)
	match u 'i'
		port(mutates p) then p = Port.create("written inside the null form, long enough for the heap")
		nothing then print("")
	end 'i'
end 'writeNulled'

function writeTagged(mutates u Tagged)
	match u 'i'
		port(mutates p) then p = Port.create("written inside the tagged word, long enough for the heap")
		other(mutates p) then p = Port.create("written inside the other case, long enough for the heap")
		nothing then print("")
	end 'i'
end 'writeTagged'

function writeNiched(mutates u Niched)
	match u 'i'
		count(mutates n) then n = 0
		nothing then print("")
	end 'i'
end 'writeNiched'

function writeTexted(mutates u Texted)
	match u 'i'
		text(mutates s) then s = "written inside the String form, long enough for the heap"
		nothing then print("")
	end 'i'
end 'writeTexted'

// The inner match stands in the outer arm itself, its subject the outer binding.
function writeDirectly(mutates o Outer) returns Turns
	return match o 'm'
		nulled(mutates u) gives match u 'i'
			port(mutates p) gives rename(p, to: "written directly in the null form, long enough for the heap")
			nothing gives 0 as Turns
		end 'i'
		tagged(mutates u) gives match u 'i'
			port(mutates p) gives rename(p, to: "written directly in the tagged word, long enough for the heap")
			other(mutates p) gives rename(p, to: "written directly in the other case, long enough for the heap")
			nothing gives 0 as Turns
		end 'i'
		niched(mutates u) gives match u 'i'
			count(mutates n) gives raise(n)
			nothing gives 0 as Turns
		end 'i'
		texted(mutates u) gives match u 'i'
			text(mutates s) gives lengthen(s)
			nothing gives 0 as Turns
		end 'i'
		nothing gives 0 as Turns
	end 'm'
end 'writeDirectly'

function rename(mutates p Port, to String) returns Turns
	p = Port.create(to)
	return 1
end 'rename'

function raise(mutates n Turns) returns Turns
	n = 999
	return 1
end 'raise'

function lengthen(mutates s String) returns Turns
	s = "{s}, lengthened directly"
	return 1
end 'lengthen'

function empty(mutates o Outer)
	match o 'm'
		nulled(mutates u) then u = Nulled.nothing
		tagged(mutates u) then u = Tagged.nothing
		niched(mutates u) then u = Niched.nothing
		texted(mutates u) then u = Texted.nothing
		nothing then print("")
	end 'm'
end 'empty'

function exercise(consumes first Outer)
	var o = first
	o.show()
	write(o)
	o.show()
	print("{writeDirectly(o)}\n")
	o.show()
	empty(o)
	o.show()
end 'exercise'

function main() returns ExitCode
	exercise(Outer.nulled(Nulled.port(Port.create("a null form's port, long enough for the heap"))))
	exercise(Outer.tagged(Tagged.port(Port.create("a tagged port, long enough for the heap"))))
	exercise(Outer.tagged(Tagged.other(Port.create("a tagged other, long enough for the heap"))))
	exercise(Outer.niched(Niched.count(5)))
	exercise(Outer.texted(Texted.text("a String form's text, long enough for the heap")))
	var one = One.wrap(Texted.text("the only carrier's text, long enough for the heap"))
	match one 'm'
		wrap(mutates u) then writeTexted(u)
		empty then print("")
	end 'm'
	one.show()
	match one 'm'
		wrap(mutates u) then u = Texted.nothing
		empty then print("")
	end 'm'
	one.show()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
nulled port a null form's port, long enough for the heap
nulled port written inside the null form, long enough for the heap
1
nulled port written directly in the null form, long enough for the heap
nulled nothing
tagged port a tagged port, long enough for the heap
tagged port written inside the tagged word, long enough for the heap
1
tagged port written directly in the tagged word, long enough for the heap
tagged nothing
tagged other a tagged other, long enough for the heap
tagged other written inside the other case, long enough for the heap
1
tagged other written directly in the other case, long enough for the heap
tagged nothing
niched count 5
niched count 0
1
niched count 999
niched nothing
texted a String form's text, long enough for the heap
texted written inside the String form, long enough for the heap
1
texted written inside the String form, long enough for the heap, lengthened directly
texted nothing
texted written inside the String form, long enough for the heap
texted nothing
```

<!-- test: self-as-the-subject -->
### `self` as the subject
A `mutates self` method that changes a payload of `self` changes the caller's value, whichever way the union is held: called on a variable, a field, an element, through a bound, from another method and from a mutating closure.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var opened as Turns

	static function create() returns Self
		return Self{opened: 0}
	end 'create'

	static function openedTimes(opened Turns) returns Self
		return Self{opened: opened}
	end 'openedTimes'
end 'Port'

union Count_
	some(n Turns)
	none

	function bump(mutates self)
		match self 'm'
			some(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("")
		end 'm'
	end 'bump'

	function twice(mutates self)
		self.bump()
		self.bump()
	end 'twice'

	function viaClosure(mutates self)
		var step = (function() gives match self 'm'
			some(mutates n) gives raise(n)
			none gives 0 as Turns
		end 'm') as Step
		_ = run(step)
	end 'viaClosure'

	function show()
		match self 'm'
			some(n) then print("count {n}\n")
			none then print("count none\n")
		end 'm'
	end 'show'
end 'Count_'

typealias Step = function() returns Turns mutates captures

union Text
	text(s String)
	none

	function extend(mutates self)
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
	end 'extend'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no text\n")
		end 'm'
	end 'show'
end 'Text'

union Held
	one(p Port)
	none

	function renew(mutates self)
		match self 'm'
			one(mutates p) then p = Port.openedTimes(3)
			none then print("")
		end 'm'
	end 'renew'

	function show()
		match self 'm'
			one(p) then print("opened {p.opened}\n")
			none then print("no port\n")
		end 'm'
	end 'show'
end 'Held'

union Either
	left(p Port)
	right(p Port)
	neither

	function renew(mutates self)
		match self 'm'
			left(mutates p) then p = Port.openedTimes(4)
			right(mutates p) then p.opened = 5
			neither then print("")
		end 'm'
	end 'renew'

	function show()
		match self 'm'
			left(p) then print("left {p.opened}\n")
			right(p) then print("right {p.opened}\n")
			neither then print("neither\n")
		end 'm'
	end 'show'
end 'Either'

union Full
	two(a String, b Turns)
	none

	function bump(mutates self)
		match self 'm'
			two(mutates a, mutates b) then joinInto(a, b: b)
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			two(a, b) then print("{a} {b}\n")
			none then print("none\n")
		end 'm'
	end 'show'
end 'Full'

union Slot uses T where T implements Droppable
	full(value T)
	empty

	function put(mutates self, consumes value T) returns bool
		var held = value
		match self 'm'
			full(mutates v) then held = exchange(v, value: held)
			empty then return false
		end 'm'
		return true
	end 'put'
end 'Slot'

typealias TextSlot = Slot with String

typealias TurnSlot = Slot with Turns

interface Bumps
	function bump(mutates self)
end 'Bumps'

union Bumped implements Bumps
	some(n Turns)
	none

	function bump(mutates self)
		match self 'm'
			some(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("")
		end 'm'
	end 'bump'
end 'Bumped'

type Rig
	export var count as Count_
	export var text as Text

	static function create() returns Self
		return Self{count: Count_.some(10), text: Text.text("rig")}
	end 'create'
end 'Rig'

typealias Counts = Array with Count_

typealias Texts = Array with Text

function joinInto(mutates a String, mutates b Turns)
	a = "{a}{b}"
	b = try b + 1 otherwise panic("many")
end 'joinInto'

function raise(mutates n Turns) returns Turns
	n = try n + 100 otherwise panic("many")
	return n
end 'raise'

function run(mutates s Step) returns Turns
	return s()
end 'run'

function bumpBoth(mutates t T) uses T where T implements Bumps
	t.bump()
	t.bump()
end 'bumpBoth'

function onParameter(mutates c Count_, mutates t Text)
	c.twice()
	t.extend()
end 'onParameter'

function main() returns ExitCode
	var c = Count_.some(1)
	c.bump()
	c.show()
	c.twice()
	c.show()
	c.viaClosure()
	c.show()
	var t = Text.text("a text that is long enough to lie on the heap")
	t.extend()
	t.show()
	onParameter(c, t: t)
	c.show()
	t.show()
	var rig = Rig.create()
	rig.count.twice()
	rig.text.extend()
	rig.count.show()
	rig.text.show()
	var counts = [Count_.some(20)]
	var texts = [Text.text("element")]
	(try counts.get(0) otherwise panic("no count")).twice()
	(try texts.get(0) otherwise panic("no text")).extend()
	for mutates each in counts 'each'
		each.bump()
	end 'each'
	for each in counts 'show'
		each.show()
	end 'show'
	for each in texts 'showTexts'
		each.show()
	end 'showTexts'
	var h = Held.one(Port.create())
	h.renew()
	h.show()
	var e = Either.left(Port.create())
	e.renew()
	e.show()
	var f = Either.right(Port.create())
	f.renew()
	f.show()
	var full = Full.two("full", b: 1)
	full.bump()
	full.show()
	var slot = TextSlot.full("first, long enough for the heap")
	print("{slot.put("second, long enough for the heap")}\n")
	match slot 'text'
		full(s) then print("{s}\n")
		empty then print("empty\n")
	end 'text'
	var turnSlot = TurnSlot.full(1)
	print("{turnSlot.put(2)}\n")
	match turnSlot 'turns'
		full(n) then print("{n}\n")
		empty then print("empty\n")
	end 'turns'
	var b = Bumped.some(1)
	bumpBoth(b)
	match b 'bumped'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'bumped'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count 2
count 4
count 104
a text that is long enough to lie on the heap+
count 106
a text that is long enough to lie on the heap++
count 12
rig+
count 23
element+
opened 3
left 4
right 5
full1 2
true
second, long enough for the heap
true
2
3
```

<!-- test: self-through-an-extension-and-a-for -->
### `self` through an interface extension and a `for`
A method of an interface extension, a `for` over a cursor that is such a union, and one that a collection makes.

```maxon
typealias Turns = int(0 to 1000)

interface Resettable
	function reset(mutates self)
end 'Resettable'

extension Resettable
	function resetTwice(mutates self)
		self.reset()
		self.reset()
	end 'resetTwice'
end 'Resettable'

union Maybe implements Resettable
	some(n Turns)
	none

	function reset(mutates self)
		match self 'm'
			some(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("none\n")
		end 'm'
	end 'reset'
end 'Maybe'

union Countdown implements Iterator with Turns
	at(n Turns)
	done

	function current() returns Turns
		return match self 'c'
			at(n) gives n
			done gives 0
		end 'c'
	end 'current'

	function advance(mutates self) throws IterationError
		match self 'a'
			at(mutates n) then try step(n)
			done then throw IterationError.exhausted
		end 'a'
	end 'advance'
end 'Countdown'

function step(mutates n Turns) throws IterationError
	if n == 1 then throw IterationError.exhausted
	n = try n - 1 otherwise panic("negative")
end 'step'

type Rocket implements Iterable with (Turns, Countdown)
	var from as Turns

	static function create(from Turns) returns Rocket
		return Rocket{from: from}
	end 'create'

	function createIterator() returns Countdown throws IterationError
		if from == 0 then throw IterationError.exhausted
		return Countdown.at(from)
	end 'createIterator'
end 'Rocket'

extension String
	function shout(mutates self) returns ByteCount
		return self.byteLength()
	end 'shout'
end 'String'

function main() returns ExitCode
	var m = Maybe.some(1)
	m.resetTwice()
	match m 'm'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'm'
	for x in Rocket.create(3) 'rocket'
		print("factory {x}\n")
	end 'rocket'
	var c = Countdown.at(3)
	for x in c 'itself'
		print("itself {x}\n")
	end 'itself'
	print("{c.current()}\n")
	var s = "a text long enough for the heap, yes"
	print("{s.shout()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
factory 3
factory 2
factory 1
itself 3
itself 2
itself 1
1
36
```

<!-- test: lent-elements-and-exchange -->
### Elements of a loop, and `exchange`
A payload of an element that a `for mutates` or a call lends, and `exchange` swapping what a payload holds.

```maxon
type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Tag
	a(p Port)
	b(p Port)
	none
end 'Tag'

union Text
	text(s String)
	none
end 'Text'

typealias Tags = Array with Tag

typealias Texts = Array with Text

type Shelf
	export var tag as Tag
	export var text as Text

	static function create() returns Self
		return Self{tag: Tag.a(Port.create("shelved, long enough for the heap")), text: Text.text("shelved text, long enough for the heap")}
	end 'create'
end 'Shelf'

function renew(mutates p Port)
	p = Port.create("renewed by a callee, long enough for the heap")
end 'renew'

function mark(mutates s String)
	s = "{s}, marked by a callee"
end 'mark'

function swapPort(mutates p Port) returns String
	let old = exchange(p, value: Port.create("exchanged in, long enough for the heap"))
	return old.name.clone()
end 'swapPort'

function swapText(mutates s String) returns String
	return exchange(s, value: "exchanged in, long enough for the heap")
end 'swapText'

function showTag(t Tag)
	match t 'm'
		a(p) then print("a {p.name}\n")
		b(p) then print("b {p.name}\n")
		none then print("none\n")
	end 'm'
end 'showTag'

function showText(t Text)
	match t 'm'
		text(s) then print("{s}\n")
		none then print("no text\n")
	end 'm'
end 'showText'

function exchanges(mutates shelf Shelf)
	match shelf.tag 'tag'
		a(mutates p) then print("was {exchange(p, value: Port.create("swapped a, long enough for the heap")).name}\n")
		b(mutates p) then print("was {swapPort(p)}\n")
		none then print("")
	end 'tag'
	match shelf.text 'text'
		text(mutates s) then print("was {swapText(s)}\n")
		none then print("")
	end 'text'
end 'exchanges'

function main() returns ExitCode
	var tags = [Tag.a(Port.create("first element, long enough for the heap")), Tag.b(Port.create("second element, long enough for the heap"))]
	var texts = [Text.text("first text, long enough for the heap"), Text.text("second text, long enough for the heap")]
	for mutates t in tags 'walkTags'
		match t 'm'
			a(mutates p) then p = Port.create("replaced in a loop, long enough for the heap")
			b(mutates p) then renew(p)
			none then print("")
		end 'm'
		showTag(t)
	end 'walkTags'
	for mutates t in texts 'walkTexts'
		match t 'm'
			text(mutates s) then mark(s)
			none then print("")
		end 'm'
		showText(t)
	end 'walkTexts'
	match try tags.get(1) otherwise panic("no tag") 'got'
		a(mutates p) then renew(p)
		b(mutates p) then p = Port.create("replaced through get, long enough for the heap")
		none then print("")
	end 'got'
	match try texts.get(0) otherwise panic("no text") 'gotText'
		text(mutates s) then s = "{s}, replaced through get"
		none then print("")
	end 'gotText'
	for t in tags 'showTags'
		showTag(t)
	end 'showTags'
	for t in texts 'showTexts'
		showText(t)
	end 'showTexts'
	var shelf = Shelf.create()
	exchanges(shelf)
	showTag(shelf.tag)
	showText(shelf.text)
	shelf.tag = Tag.b(Port.create("shelved b, long enough for the heap"))
	exchanges(shelf)
	showTag(shelf.tag)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a replaced in a loop, long enough for the heap
b renewed by a callee, long enough for the heap
first text, long enough for the heap, marked by a callee
second text, long enough for the heap, marked by a callee
a replaced in a loop, long enough for the heap
b replaced through get, long enough for the heap
first text, long enough for the heap, marked by a callee, replaced through get
second text, long enough for the heap, marked by a callee
was shelved, long enough for the heap
was shelved text, long enough for the heap
a swapped a, long enough for the heap
exchanged in, long enough for the heap
was shelved b, long enough for the heap
was exchanged in, long enough for the heap
b exchanged in, long enough for the heap
```

<!-- test: payloads-of-other-types -->
### A float, a map, a tuple and a function value
Each is replaced and then changed where it lies.

```maxon
typealias Turns = int(0 to 1000)

typealias Ratio = float(0.0 to f64.max)

typealias Names = Map with (String, Turns)

typealias Pairs = (String, Turns)

typealias Fn = function() returns Turns

union Held
	ratio(r Ratio, tag Turns)
	table(m Names)
	pair(p Pairs)
	call(f Fn)
	none

	function show()
		match self 'm'
			ratio(r, t) then print("ratio {r} {t}\n")
			table(m) then print("table {m.count()}\n")
			pair(p) then print("pair {p.0} {p.1}\n")
			call(f) then print("call {f()}\n")
			none then print("none\n")
		end 'm'
	end 'show'
end 'Held'

function one() returns Turns
	return 1
end 'one'

function halve(mutates r Ratio)
	r = try (r / 2.0) as Ratio otherwise panic("ratio")
end 'halve'

function exercise(consumes first Held)
	var h = first
	h.show()
	match h 'replace'
		ratio(mutates r, _) then r = 8.0 as Ratio
		table(mutates m) then m = Names.create()
		pair(mutates p) then p = ("replaced pair, long enough for the heap", 2)
		call(mutates f) then f = function() gives 2
		none then print("")
	end 'replace'
	h.show()
	match h 'change'
		ratio(mutates r, _) then halve(r)
		table(mutates m) then m.upsert("key long enough for the heap", value: 5)
		pair(mutates p) then p.0 = "changed element, long enough for the heap"
		call(mutates f) then f = one
		none then print("")
	end 'change'
	h.show()
end 'exercise'

function main() returns ExitCode
	exercise(Held.ratio(1.5, tag: 3))
	var names = Names.create()
	names.upsert("first key long enough for the heap", value: 1)
	exercise(Held.table(names))
	exercise(Held.pair(("first pair, long enough for the heap", 1)))
	let k = 7 as Turns
	exercise(Held.call(function() gives k))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ratio 1.5 3
ratio 8.0 3
ratio 4.0 3
table 1
table 0
table 1
pair first pair, long enough for the heap 1
pair replaced pair, long enough for the heap 2
pair changed element, long enough for the heap 2
call 7
call 2
call 1
```

<!-- test: interface-payloads-and-function-values -->
### An interface payload, and a call through a function value
The place of a payload is given to a function value as it is to a function.

```maxon
typealias Turns = int(0 to 1000)

interface Shape
	function grow(mutates self)
	function size() returns Turns
end 'Shape'

type Square implements Shape
	var side as Turns

	static function create(side Turns) returns Self
		return Self{side: side}
	end 'create'

	function grow(mutates self)
		self.side = try self.side + 1 otherwise panic("big")
	end 'grow'

	function size() returns Turns
		return self.side
	end 'size'
end 'Square'

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Held
	shape(s Shape)
	none
end 'Held'

union Tag
	a(p Port)
	b(p Port)
	none
end 'Tag'

typealias Renew = function(mutates Port)

function renew(mutates p Port)
	p = Port.create("renewed through a function value, long enough for the heap")
end 'renew'

function grown(mutates s Shape)
	s.grow()
end 'grown'

function change(mutates h Held)
	match h 'm'
		shape(mutates s) then grown(s)
		none then print("")
	end 'm'
end 'change'

function replace(mutates h Held)
	match h 'm'
		shape(mutates s) then s = Square.create(40)
		none then print("")
	end 'm'
end 'replace'

function viaValue(mutates t Tag, f Renew)
	match t 'm'
		a(mutates p) then f(p)
		b(mutates p) then f(p)
		none then print("")
	end 'm'
end 'viaValue'

function show(h Held)
	match h 'm'
		shape(s) then print("{s.size()}\n")
		none then print("none\n")
	end 'm'
end 'show'

function main() returns ExitCode
	var h = Held.shape(Square.create(1))
	change(h)
	show(h)
	replace(h)
	change(h)
	show(h)
	var t = Tag.b(Port.create("a port, long enough for the heap"))
	viaValue(t, f: renew)
	match t 'show'
		a(p) then print("a {p.name}\n")
		b(p) then print("b {p.name}\n")
		none then print("")
	end 'show'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
41
b renewed through a function value, long enough for the heap
```

<!-- test: promises-and-the-library-option -->
### A promise, the library's `Option`, and a value that is never made
An assignment whose value fails leaves the payload as it was.

```maxon
typealias Turns = int(0 to 1000)

typealias TurnsPromise = Promise with Turns

union Job
	running(p TurnsPromise)
	idle
end 'Job'

enum Stop implements Error
	now
end 'Stop'

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

typealias MaybeTurns = Option with Turns

typealias MaybeText = Option with String

typealias MaybePort = Option with Port

function slow(n Turns) returns Turns
	return n
end 'slow'

function restart(mutates job Job)
	match job 'm'
		running(mutates p) then exchange(p, value: async slow(2)).cancel()
		idle then print("")
	end 'm'
end 'restart'

function build(seed String) returns String throws Stop
	if seed.byteLength() > 0 then throw Stop.now
	return "built from {seed}"
end 'build'

function rebuild(mutates t MaybeText) throws Stop
	match t 'm'
		some(mutates s) then s = try build(s)
		none then print("")
	end 'm'
end 'rebuild'

function options()
	var turns = MaybeTurns.some(1)
	match turns 'm'
		some(mutates n) then n = try n + 1 otherwise panic("many")
		none then print("")
	end 'm'
	var text = MaybeText.some("an optional text, long enough for the heap")
	try rebuild(text) otherwise ignore
	match text 'kept'
		some(mutates s) then s = "{s}, after a value that was never made"
		none then print("")
	end 'kept'
	var port = MaybePort.some(Port.create("an optional port, long enough for the heap"))
	match port 'p'
		some(mutates p) then p = Port.create("{p.name}, replaced by one made of it")
		none then print("")
	end 'p'
	match turns 'showTurns'
		some(n) then print("{n}\n")
		none then print("none\n")
	end 'showTurns'
	match text 'showText'
		some(s) then print("{s}\n")
		none then print("none\n")
	end 'showText'
	match port 'showPort'
		some(p) then print("{p.name}\n")
		none then print("none\n")
	end 'showPort'
end 'options'

function main() returns ExitCode
	var job = Job.running(async slow(1))
	restart(job)
	match job 'take'
		running(p) then print("running\n")
		idle then print("idle\n")
	end 'take'
	match consumes job 'done'
		running(p) then print("{await p}\n")
		idle then print("idle\n")
	end 'done'
	options()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
running
2
2
an optional text, long enough for the heap, after a value that was never made
an optional port, long enough for the heap, replaced by one made of it
```

<!-- test: closures-and-parallel-loops-around-a-binding -->
### Closures and `parallel` loops
A closure reads the binding, and a `parallel` loop runs inside and around the arm.

```maxon
typealias Turns = int(0 to 1000)

typealias Totals = Array with Turns

union Value
	count(n Turns)
	words(w Totals)
	none

	function spread(mutates self)
		match self 'm'
			count(mutates n) then n = try n + 1 otherwise panic("many")
			words(mutates w) then doubleAll(w)
			none then print("")
		end 'm'
		var seen = [1 as Turns, 2, 3]
		parallel x in seen 'p'
			match self 'q'
				count(k) then x = try x + k otherwise panic("many")
				words(_) then x = 0
				none then x = 0
			end 'q'
		end 'p'
		for x in seen 'each'
			print("seen {x}\n")
		end 'each'
	end 'spread'
end 'Value'

function doubleAll(mutates w Totals)
	parallel x in w 'd'
		x = try x * 2 otherwise panic("many")
	end 'd'
end 'doubleAll'

function inside(mutates v Value)
	match v 'm'
		count(mutates n) then n = sum(n)
		words(mutates w) then doubleAll(w)
		none then print("")
	end 'm'
end 'inside'

function sum(n Turns) returns Turns
	var xs = [1 as Turns, 2, 3]
	parallel x in xs 'p'
		x = try x + n otherwise panic("many")
	end 'p'
	var total = 0 as Turns
	for x in xs 'each'
		total = try total + x otherwise panic("many")
	end 'each'
	return total
end 'sum'

function show(v Value)
	match v 'm'
		count(n) then print("{n}\n")
		words(w) then print("{w.count()} {try w.get(0) otherwise panic("empty")}\n")
		none then print("none\n")
	end 'm'
end 'show'

union Text
	text(s String)
	none
end 'Text'

typealias Show = function() returns ByteCount

function use(f Show) returns ByteCount
	return f()
end 'use'

function write(mutates s String, seen ByteCount)
	s = "{seen} seen, then written, long enough for the heap"
end 'write'

function change(mutates t Text)
	match t 'm'
		text(mutates s) then write(s, seen: use(function() gives s.byteLength()))
		none then print("")
	end 'm'
end 'change'

function capture(mutates t Text)
	match t 'm'
		text(mutates s) then s = "{use(function() gives s.byteLength())} captured, long enough for the heap"
		none then print("")
	end 'm'
end 'capture'

function main() returns ExitCode
	var v = Value.count(5)
	v.spread()
	inside(v)
	show(v)
	var w = Value.words([4 as Turns])
	inside(w)
	show(w)
	var lits = [Value.count(1)]
	for mutates x in lits 'lit'
		match x 'x'
			count(mutates n) then parallelRead(n)
			words(_) then print("")
			none then print("")
		end 'x'
	end 'lit'
	var t = Text.text("before, long enough for the heap")
	change(t)
	capture(t)
	match t 'show'
		text(s) then print("{s}\n")
		none then print("")
	end 'show'
	return 0
end 'main'

function parallelRead(mutates n Turns)
	var seen = [0 as Turns, 1]
	parallel x in seen 'r'
		x = try x + n otherwise panic("many")
	end 'r'
	for x in seen 'each'
		print("read {x}\n")
	end 'each'
	n = 2
end 'parallelRead'
```
```exitcode
0
```
```stdout
seen 7
seen 8
seen 9
24
1 8
read 1
read 2
47 captured, long enough for the heap
```

<!-- test: the-only-write-is-through-a-binding -->
### A function whose only write is through a binding
The call runs although its result is discarded, and what was read before it is read again after it.

```maxon
typealias Turns = int(0 to 1000)

union Value
	count(n Turns)
	none
end 'Value'

union Held
	count(n Turns, tag Turns)
	none
end 'Held'

union Text
	text(s String)
	none
end 'Text'

type Rig
	export var value as Value

	static function create() returns Self
		return Self{value: Value.count(1)}
	end 'create'
end 'Rig'

function setNiche(mutates v Value) returns Turns
	match v 'm'
		count(mutates n) then n = 41
		none then print("")
	end 'm'
	return 0
end 'setNiche'

function setBox(mutates v Held) returns Turns
	match v 'm'
		count(mutates n, _) then n = 42
		none then print("")
	end 'm'
	return 0
end 'setBox'

function setRig(mutates r Rig) returns Turns
	match r.value 'm'
		count(mutates n) then n = 43
		none then print("")
	end 'm'
	return 0
end 'setRig'

function setText(mutates v Text)
	match v 'm'
		text(mutates s) then s = "written by the only write, long enough for the heap"
		none then print("")
	end 'm'
end 'setText'

function read(v Value) returns Turns
	return match v 'm'
		count(n) gives n
		none gives 0
	end 'm'
end 'read'

function main() returns ExitCode
	var v = Value.count(1)
	let before = read(v)
	_ = setNiche(v)
	print("{before} {read(v)}\n")
	var h = Held.count(1, tag: 2)
	match h 'before'
		count(n, _) then print("{n}\n")
		none then print("none\n")
	end 'before'
	_ = setBox(h)
	match h 'after'
		count(n, _) then print("{n}\n")
		none then print("none\n")
	end 'after'
	var rig = Rig.create()
	let was = read(rig.value)
	_ = setRig(rig)
	print("{was} {read(rig.value)}\n")
	var t = Text.text("before the only write, long enough for the heap")
	setText(t)
	match t 'text'
		text(s) then print("{s}\n")
		none then print("none\n")
	end 'text'
	var w = Value.count(3)
	let low = read(w)
	match w 'm'
		count(mutates n) then n = 500
		none then print("")
	end 'm'
	if read(w) > 100 then print("raised from {low}\n")
	var x = Value.count(7)
	match x 'm'
		count(mutates n) then x2(n)
		none then print("")
	end 'm'
	print("{read(x)}\n")
	var y = Value.count(2)
	let both = match y 'm'
		count(mutates n) gives pairUp(x2AndGive(n), after: n)
		none gives 0 as Turns
	end 'm'
	print("{both} {read(y)}\n")
	return 0
end 'main'

function x2AndGive(mutates n Turns) returns Turns
	x2(n)
	x2(n)
	return 1
end 'x2AndGive'

function pairUp(a Turns, after Turns) returns Turns
	return try a * 100 + after otherwise panic("many")
end 'pairUp'

function x2(mutates n Turns)
	n = try n * 2 otherwise panic("many")
end 'x2'
```
```exitcode
0
```
```stdout
1 41
1
42
1 43
written by the only write, long enough for the heap
raised from 3
14
108 8
```

<!-- test: a-table-key-stored-through-a-binding -->
### A table key stored through a binding
The key written through the binding is the one a later read indexes the table with.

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

	static function create() returns Self
		return Self{nodes: Nodes.create(), link: Link.nowhere}
	end 'create'

	function grow(mutates self)
		let k = self.nodes.push(7)
		self.link = Link.to(k)
		let next = self.nodes.push(8)
		match self.link 'link'
			to(mutates q) then q = next
			nowhere then print("")
		end 'link'
	end 'grow'

	function value() returns Count
		return match self.link 'link'
			to(k) gives self.nodes.get(k)
			nowhere gives 0
		end 'link'
	end 'value'
end 'Tree'

function main() returns ExitCode
	var t = Tree.create()
	t.grow()
	print("{t.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8
```

<!-- test: error.an-interface-value-of-a-union-whose-method-changes-self -->
### An interface value of a union whose method changes `self`
A table passes the value an interface value holds, so a method that replaces a union held as its value has no place to write it to.

```maxon
typealias Turns = int(0 to 1000)

interface Resettable
	function reset(mutates self)
end 'Resettable'

union Maybe implements Resettable
	some(n Turns)
	none

	function reset(mutates self)
		match self 'm'
			some(mutates n) then n = 0
			none then print("none\n")
		end 'm'
	end 'reset'
end 'Maybe'

function main() returns ExitCode
	var r = Maybe.some(7) as Resettable
	r.reset()
	return 0
end 'main'
```
```maxoncstderr
error E9000: specs/match-mutates/error.an-interface-value-of-a-union-whose-method-changes-self.maxon:21:16: Unsupported: an interface value of a 'Maybe', whose 'reset' changes the payload that 'self' is held as, which a table passes by value: call it on the value, or through a bound of a type parameter
```
