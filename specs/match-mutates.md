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
A borrow of a `self` that no method replaces holds nothing, yet the function value could read it in the arm.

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
### A promise, a generic `Slot`, and a value that is never made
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

typealias MaybeTurns = Slot with Turns

typealias MaybeText = Slot with String

typealias MaybePort = Slot with Port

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

union Slot uses T
	some(value T)
	none
end 'Slot'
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

<!-- test: an-interface-value-of-a-union-whose-method-changes-self -->
### An interface value of a union whose method changes `self`
A call through a table gives a `mutates self` method the place of the value the box holds, so what it writes is read back.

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
	match try r as Maybe otherwise panic("no Maybe") 'm'
		some(n) then print("some {n}\n")
		none then print("none\n")
	end 'm'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
some 0
```

<!-- test: every-form-held-as-a-value-through-an-interface -->
### Every form of union held as a value, through an interface
A union held with a niche, with a null, as a String and as a tagged word has a payload replaced through an interface value, the old one dropped once.

```maxon
typealias Turns = int(0 to 1000)

interface Refills
	function refill(mutates self, label String)
	function show()
end 'Refills'

type Port
	export var name as String

	static function named(name String) returns Self
		return Self{name: name.clone()}
	end 'named'
end 'Port'

type Pipe
	export var bore as String

	static function named(bore String) returns Self
		return Self{bore: bore.clone()}
	end 'named'
end 'Pipe'

union Niche implements Refills
	some(n Turns)
	none

	function refill(mutates self, label String)
		match self 'm'
			some(mutates n) then n = try label.byteLength() as Turns otherwise panic("long label")
			none then print("no number for {label}\n")
		end 'm'
	end 'refill'

	function show()
		match self 'm'
			some(n) then print("number {n}\n")
			none then print("no number\n")
		end 'm'
	end 'show'
end 'Niche'

union Null implements Refills
	some(p Port)
	none

	function refill(mutates self, label String)
		match self 'm'
			some(mutates p) then p = Port.named("port refilled with {label}")
			none then print("no port for {label}\n")
		end 'm'
	end 'refill'

	function show()
		match self 'm'
			some(p) then print("{p.name}\n")
			none then print("no port\n")
		end 'm'
	end 'show'
end 'Null'

union Text implements Refills
	text(s String)
	none

	function refill(mutates self, label String)
		match self 'm'
			text(mutates s) then s = "text refilled with {label}"
			none then print("no text for {label}\n")
		end 'm'
	end 'refill'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no text\n")
		end 'm'
	end 'show'
end 'Text'

union Tagged implements Refills
	port(p Port)
	pipe(q Pipe)
	none

	function refill(mutates self, label String)
		match self 'm'
			port(mutates p) then p = Port.named("tagged port refilled with {label}")
			pipe(mutates q) then q = Pipe.named("tagged pipe refilled with {label}")
			none then print("nothing for {label}\n")
		end 'm'
	end 'refill'

	function show()
		match self 'm'
			port(p) then print("{p.name}\n")
			pipe(q) then print("{q.bore}\n")
			none then print("nothing\n")
		end 'm'
	end 'show'
end 'Tagged'

function twice(mutates r Refills, label String)
	r.refill("{label}, once")
	r.show()
	r.refill("{label}, twice")
	r.show()
end 'twice'

function main() returns ExitCode
	let seed = "a label long enough to lie on the heap"
	var niche = Niche.some(1) as Refills
	var null = Null.some(Port.named("first {seed}")) as Refills
	var text = Text.text("first {seed}") as Refills
	var port = Tagged.port(Port.named("first {seed}")) as Refills
	var pipe = Tagged.pipe(Pipe.named("first {seed}")) as Refills
	var empty = Niche.none as Refills
	var missing = Null.none as Refills
	var blank = Text.none as Refills
	var bare = Tagged.none as Refills
	twice(niche, label: seed)
	twice(null, label: seed)
	twice(text, label: seed)
	twice(port, label: seed)
	twice(pipe, label: seed)
	twice(empty, label: "none")
	twice(missing, label: "none")
	twice(blank, label: "none")
	twice(bare, label: "none")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
number 44
number 45
port refilled with a label long enough to lie on the heap, once
port refilled with a label long enough to lie on the heap, twice
text refilled with a label long enough to lie on the heap, once
text refilled with a label long enough to lie on the heap, twice
tagged port refilled with a label long enough to lie on the heap, once
tagged port refilled with a label long enough to lie on the heap, twice
tagged pipe refilled with a label long enough to lie on the heap, once
tagged pipe refilled with a label long enough to lie on the heap, twice
no number for none, once
no number
no number for none, twice
no number
no port for none, once
no port
no port for none, twice
no port
no text for none, once
no text
no text for none, twice
no text
nothing for none, once
nothing
nothing for none, twice
nothing
```

<!-- test: where-an-interface-value-lies -->
### Where an interface value lies
The value is changed in a local, a field, an element and a `mutates` parameter, in an array that also holds a record and a union held in a box.

```maxon
typealias Turns = int(0 to 1000)

interface Bumps
	function bump(mutates self)
	function show()
end 'Bumps'

union Word implements Bumps
	text(s String)
	none

	function bump(mutates self)
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			text(s) then print("word {s}\n")
			none then print("no word\n")
		end 'm'
	end 'show'
end 'Word'

union Tally implements Bumps
	at(n Turns)
	none

	function bump(mutates self)
		match self 'm'
			at(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			at(n) then print("tally {n}\n")
			none then print("no tally\n")
		end 'm'
	end 'show'
end 'Tally'

union Boxed implements Bumps
	pair(low Turns, high Turns)
	none

	function bump(mutates self)
		match self 'm'
			pair(mutates low, mutates high) then spread(low, high: high)
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			pair(low, high) then print("boxed {low} {high}\n")
			none then print("no pair\n")
		end 'm'
	end 'show'
end 'Boxed'

type Counter implements Bumps
	var n as Turns

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("many")
	end 'bump'

	function show()
		print("counter {n}\n")
	end 'show'
end 'Counter'

typealias Bumpers = Array with Bumps

type Rig
	export var one as Bumps

	static function create() returns Self
		return Self{one: Word.text("in a field, long enough for the heap")}
	end 'create'
end 'Rig'

function spread(mutates low Turns, mutates high Turns)
	low = try low + 1 otherwise panic("many")
	high = try high + 2 otherwise panic("many")
end 'spread'

function twice(mutates b Bumps)
	b.bump()
	b.bump()
end 'twice'

function main() returns ExitCode
	var local = Word.text("in a local, long enough for the heap") as Bumps
	local.bump()
	local.show()
	twice(local)
	local.show()
	var rig = Rig.create()
	rig.one.bump()
	rig.one.show()
	twice(rig.one)
	rig.one.show()
	var all = Bumpers from [Word.text("in an element, long enough for the heap"), Tally.at(1), Boxed.pair(1, high: 1), Counter.create()]
	(try all.get(0) otherwise panic("no element")).bump()
	(try all.get(1) otherwise panic("no element")).bump()
	for mutates each in all 'each'
		each.bump()
		twice(each)
	end 'each'
	for each in all 'show'
		each.show()
	end 'show'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
word in a local, long enough for the heap+
word in a local, long enough for the heap+++
word in a field, long enough for the heap+
word in a field, long enough for the heap+++
word in an element, long enough for the heap++++
tally 5
boxed 4 7
counter 3
```

<!-- test: a-change-of-a-cloned-interface-value -->
### A change of one clone
A clone of an interface value and the value it was made from are changed apart.

```maxon
typealias Turns = int(0 to 1000)

interface Bumps extends Cloneable
	function bump(mutates self)
	function show()
end 'Bumps'

union Word implements Bumps
	text(s String)
	none

	function bump(mutates self)
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no word\n")
		end 'm'
	end 'show'
end 'Word'

type Port
	export var name as String

	static function named(name String) returns Self
		return Self{name: name.clone()}
	end 'named'

end 'Port'

union Held implements Bumps
	one(p Port)
	none

	function bump(mutates self)
		match self 'm'
			one(mutates p) then p = Port.named("{p.name}+")
			none then print("")
		end 'm'
	end 'bump'

	function show()
		match self 'm'
			one(p) then print("{p.name}\n")
			none then print("no port\n")
		end 'm'
	end 'show'
end 'Held'

function split(consumes a Bumps)
	var b = a.clone()
	var kept = a
	b.bump()
	kept.show()
	b.show()
	kept.bump()
	kept.bump()
	kept.show()
	b.show()
end 'split'

function main() returns ExitCode
	split(Word.text("a word long enough to lie on the heap"))
	split(Held.one(Port.named("a port name long enough to lie on the heap")))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a word long enough to lie on the heap
a word long enough to lie on the heap+
a word long enough to lie on the heap++
a word long enough to lie on the heap+
a port name long enough to lie on the heap
a port name long enough to lie on the heap+
a port name long enough to lie on the heap++
a port name long enough to lie on the heap+
```

<!-- test: a-method-that-writes-and-then-throws -->
### A method that writes and then throws
What a method wrote before it failed stays written.

```maxon
typealias Turns = int(0 to 1000)

enum Stop implements Error
	full
end 'Stop'

interface Fills
	function fill(mutates self) throws Stop
	function show()
end 'Fills'

union Word implements Fills
	text(s String)
	none

	function fill(mutates self) throws Stop
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
		throw Stop.full
	end 'fill'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no word\n")
		end 'm'
	end 'show'
end 'Word'

function main() returns ExitCode
	var w = Word.text("written before the throw, long enough for the heap") as Fills
	try w.fill() otherwise 'thrown1'
		print("threw\n")
	end 'thrown1'
	w.show()
	try w.fill() otherwise 'thrown2'
		print("threw\n")
	end 'thrown2'
	w.show()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
threw
written before the throw, long enough for the heap+
threw
written before the throw, long enough for the heap++
```

<!-- test: a-receiver-after-more-arguments-than-registers -->
### A method with more arguments than registers
The place reaches the method where the call passes it on the stack, floats among the arguments.

```maxon
typealias Turns = int(0 to 1000)

typealias Ratio = float(0.0 to 1000.0)

interface Takes
	function words(mutates self, a Turns, b Turns, c Turns, d Turns, e Turns, f Turns, g Turns, h Turns, i Turns, j Turns, k String) returns Turns
	function mixed(mutates self, a Ratio, b Turns, c Ratio, d String, e Ratio, f Ratio, g Ratio, h Ratio, i Ratio, j Ratio, k Ratio, l Turns)
	function floats(mutates self, a Ratio, b Ratio, c Ratio, d Ratio, e Ratio, f Ratio, g Ratio, h Ratio, i Ratio, j Ratio) returns Ratio
	function show()
end 'Takes'

union Word implements Takes
	text(s String)
	none

	function words(mutates self, a Turns, b Turns, c Turns, d Turns, e Turns, f Turns, g Turns, h Turns, i Turns, j Turns, k String) returns Turns
		match self 'm'
			text(mutates s) then s = "words {a} {b} {c} {d} {e} {f} {g} {h} {i} {j} {k}"
			none then print("")
		end 'm'
		return j
	end 'words'

	function mixed(mutates self, a Ratio, b Turns, c Ratio, d String, e Ratio, f Ratio, g Ratio, h Ratio, i Ratio, j Ratio, k Ratio, l Turns)
		match self 'm'
			text(mutates s) then s = "mixed {a} {b} {c} {d} {e} {f} {g} {h} {i} {j} {k} {l}"
			none then print("")
		end 'm'
	end 'mixed'

	function floats(mutates self, a Ratio, b Ratio, c Ratio, d Ratio, e Ratio, f Ratio, g Ratio, h Ratio, i Ratio, j Ratio) returns Ratio
		match self 'm'
			text(mutates s) then s = "floats {a} {b} {c} {d} {e} {f} {g} {h} {i} {j}"
			none then print("")
		end 'm'
		return j
	end 'floats'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no word\n")
		end 'm'
	end 'show'
end 'Word'

function main() returns ExitCode
	var w = Word.text("nothing yet, long enough for the heap") as Takes
	print("{w.words(1, b: 2, c: 3, d: 4, e: 5, f: 6, g: 7, h: 8, i: 9, j: 10, k: "a string argument long enough for the heap")}\n")
	w.show()
	w.mixed(1.5, b: 2, c: 3.5, d: "another string argument long enough for the heap", e: 5.5, f: 6.5, g: 7.5, h: 8.5, i: 9.5, j: 10.5, k: 11.5, l: 12)
	w.show()
	print("{w.floats(1.5, b: 2.5, c: 3.5, d: 4.5, e: 5.5, f: 6.5, g: 7.5, h: 8.5, i: 9.5, j: 10.5)}\n")
	w.show()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
words 1 2 3 4 5 6 7 8 9 10 a string argument long enough for the heap
mixed 1.5 2 3.5 another string argument long enough for the heap 5.5 6.5 7.5 8.5 9.5 10.5 11.5 12
10.5
floats 1.5 2.5 3.5 4.5 5.5 6.5 7.5 8.5 9.5 10.5
```

<!-- test: a-method-that-delegates-through-an-interface -->
### A method that only delegates
A method that hands `self` to another `mutates self` method, through an interface value, an interface extension and a generic instantiated at the interface type.

```maxon
typealias Turns = int(0 to 1000)

interface Bumps
	function bump(mutates self)
	function twice(mutates self)
	function show()
end 'Bumps'

extension Bumps
	function fourTimes(mutates self)
		self.twice()
		self.twice()
	end 'fourTimes'
end 'Bumps'

union Word implements Bumps
	text(s String)
	none

	function bump(mutates self)
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
	end 'bump'

	function twice(mutates self)
		self.bump()
		self.bump()
	end 'twice'

	function show()
		match self 'm'
			text(s) then print("{s}\n")
			none then print("no word\n")
		end 'm'
	end 'show'
end 'Word'

function bumpEach(mutates x T) uses T where T implements Bumps
	x.bump()
	x.twice()
	x.fourTimes()
end 'bumpEach'

function main() returns ExitCode
	var w = Word.text("delegated, and long enough for the heap ") as Bumps
	w.twice()
	w.show()
	w.fourTimes()
	w.show()
	bumpEach(w)
	w.show()
	var direct = Word.text("direct, and long enough for the heap ")
	direct.fourTimes()
	direct.show()
	bumpEach(direct)
	direct.show()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
delegated, and long enough for the heap ++
delegated, and long enough for the heap ++++++
delegated, and long enough for the heap +++++++++++++
direct, and long enough for the heap ++++
direct, and long enough for the heap +++++++++++
```

<!-- test: a-widened-result-of-a-method-that-changes-self -->
### A widened result
A value held at an interface instance with a wider result calls the method through a stub, which passes on the place of `self` and of each `mutates` argument.

```maxon
typealias Turns = int(0 to 1000)

interface Named
	function name() returns String
end 'Named'

interface Makes uses Item
	function make(mutates self, mutates log String, mutates count Turns) returns Item
	function show()
end 'Makes'

type Port implements Named
	var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function name() returns String
		return text.clone()
	end 'name'
end 'Port'

union Maker implements Makes with Port
	at(p Port)
	none

	function make(mutates self, mutates log String, mutates count Turns) returns Port
		match self 'm'
			at(mutates p) then p = Port.create("{p.name()}+")
			none then print("")
		end 'm'
		log = "{log}made;"
		count = try count + 1 otherwise panic("many")
		return Port.create("made {count}")
	end 'make'

	function show()
		match self 'm'
			at(p) then print("{p.name()}\n")
			none then print("no port\n")
		end 'm'
	end 'show'
end 'Maker'

type Record implements Makes with Port
	var made as Turns

	static function create() returns Self
		return Self{made: 0}
	end 'create'

	function make(mutates self, mutates log String, mutates count Turns) returns Port
		made = try made + 1 otherwise panic("many")
		log = "{log}record;"
		count = try count + 1 otherwise panic("many")
		return Port.create("record {made}")
	end 'make'

	function show()
		print("record made {made}\n")
	end 'show'
end 'Record'

typealias AnyMaker = Makes with Named

function drive(mutates maker AnyMaker)
	var log = "a log long enough to lie on the heap: "
	var count = 0 as Turns
	print("{maker.make(log, count: count).name()}\n")
	print("{maker.make(log, count: count).name()}\n")
	maker.show()
	print("{log} {count}\n")
end 'drive'

function main() returns ExitCode
	var m = Maker.at(Port.create("a port long enough to lie on the heap")) as AnyMaker
	drive(m)
	var r = Record.create() as AnyMaker
	drive(r)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
made 1
made 2
a port long enough to lie on the heap++
a log long enough to lie on the heap: made;made; 2
record 1
record 2
record made 2
a log long enough to lie on the heap: record;record; 2
```

<!-- test: a-for-over-an-interface-valued-cursor -->
### A `for` over an interface-valued cursor
Each pass moves the value in the box on.

```maxon
typealias Turns = int(0 to 1000)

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

typealias TurnCursor = Iterator with Turns

function step(mutates n Turns) throws IterationError
	if n == 1 then throw IterationError.exhausted
	n = try n - 1 otherwise panic("negative")
end 'step'

function walk(mutates cursor TurnCursor)
	for x in cursor 'each'
		print("{x}\n")
	end 'each'
	print("left at {cursor.current()}\n")
end 'walk'

function main() returns ExitCode
	var c = Countdown.at(3) as TurnCursor
	walk(c)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
2
1
left at 1
```

<!-- test: a-for-over-a-temporary-cursor-that-is-replaced -->
### A `for` over a cursor that is no place
A temporary or a constant that is such a union is the loop's own, replaced as it moves on and dropped once.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var left as Turns

	static function create(name String, left Turns) returns Self
		return Self{name: name.clone(), left: left}
	end 'create'
end 'Port'

union Countdown implements Iterator with Turns
	at(p Port)
	done

	function current() returns Turns
		return match self 'c'
			at(p) gives p.left
			done gives 0
		end 'c'
	end 'current'

	function advance(mutates self) throws IterationError
		match self 'a'
			at(mutates p) then try shorten(p)
			done then throw IterationError.exhausted
		end 'a'
	end 'advance'
end 'Countdown'

function shorten(mutates p Port) throws IterationError
	if p.left == 1 then throw IterationError.exhausted
	p = Port.create("{p.name}+", left: try p.left - 1 otherwise panic("negative"))
end 'shorten'

function make(left Turns) returns Countdown
	return Countdown.at(Port.create("a temporary cursor whose name lies on the heap", left: left))
end 'make'

let start = Countdown.at(Port.create("a constant cursor whose name lies on the heap", left: 2))

function main() returns ExitCode
	for x in make(3) 'call'
		print("{x}\n")
		break 'call'
	end 'call'
	for x in make(3) 'all'
		print("{x}\n")
	end 'all'
	for x in start 'constant'
		print("{x}\n")
	end 'constant'
	for x in start 'again'
		print("{x}\n")
	end 'again'
	for i in 2 upto 4 'loop'
		for x in make(i) 'inner'
			print("{x}\n")
		end 'inner'
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
3
2
1
2
1
2
1
2
1
3
2
1
```

<!-- test: an-extension-of-String-through-an-interface -->
### An extension of `String` through an interface
A `mutates self` method of a String is given the place of its two words, with arguments on the stack.

```maxon
typealias Turns = int(0 to 1000)

interface Tags
	function tag(mutates self, a Turns, b Turns, c Turns, d Turns, e Turns, f Turns, g Turns, h Turns, label String) returns String
	function size(mutates self) returns ByteCount
	function read() returns ByteCount
end 'Tags'

extension String implements Tags
	function tag(mutates self, a Turns, b Turns, c Turns, d Turns, e Turns, f Turns, g Turns, h Turns, label String) returns String
		return "{self} {a}{b}{c}{d}{e}{f}{g}{h} {label}"
	end 'tag'

	function size(mutates self) returns ByteCount
		return self.byteLength()
	end 'size'

	function read() returns ByteCount
		return self.byteLength()
	end 'read'
end 'String'

function use(mutates t Tags)
	print("{t.tag(1, b: 2, c: 3, d: 4, e: 5, f: 6, g: 7, h: 8, label: "a label long enough to lie on the heap")}\n")
	print("{t.size()} {t.read()}\n")
end 'use'

function main() returns ExitCode
	var short = "short" as Tags
	use(short)
	var long = "a text long enough to lie on the heap, yes" as Tags
	use(long)
	var s = "a local text long enough to lie on the heap"
	print("{s.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
short 12345678 a label long enough to lie on the heap
5 5
a text long enough to lie on the heap, yes 12345678 a label long enough to lie on the heap
42 42
43
```

<!-- test: an-interpolation-that-changes-self -->
### An interpolation whose `toString` changes `self`
The call an interpolation makes through a bound gives the method the place, and what it lent is read again after.

```maxon
typealias Turns = int(0 to 1000)

interface Counts
	function toString(mutates self) returns String
	function show()
end 'Counts'

union Word implements Counts
	text(s String)
	none

	function toString(mutates self) returns String
		match self 'm'
			text(mutates s) then s = "{s}+"
			none then print("")
		end 'm'
		return match self 'r'
			text(s) gives s.clone()
			none gives "none"
		end 'r'
	end 'toString'

	function show()
		match self 'm'
			text(s) then print("now {s}\n")
			none then print("now none\n")
		end 'm'
	end 'show'
end 'Word'

union Plain implements Counts
	at(n Turns)
	none

	function toString(mutates self) returns String
		return match self 'r'
			at(n) gives "at {n}"
			none gives "none"
		end 'r'
	end 'toString'

	function show()
		print("plain\n")
	end 'show'
end 'Plain'

typealias Words = Array with Word

union Holder uses T where T implements Droppable
	full(value T, mark Turns)
	empty
end 'Holder'

typealias WordHolder = Holder with Word

function show(mutates x T) uses T where T implements Counts
	print("{x}\n")
	print("{x}\n")
end 'show'

function showElements(mutates items Array with T) uses T where T implements Counts and Droppable
	for mutates item in items 'each'
		print("{item}\n")
		item.show()
		print("{item}\n")
	end 'each'
end 'showElements'

function showPayload(mutates holder Holder with T) uses T where T implements Counts and Droppable
	match holder 'h'
		full(mutates value, mark) then showBoth("{value} {mark}", shown: value)
		empty then print("empty\n")
	end 'h'
end 'showPayload'

function showBoth(text String, shown T) uses T where T implements Counts
	print("{text}\n")
	shown.show()
end 'showBoth'

function main() returns ExitCode
	var w = Word.text("a word long enough to lie on the heap")
	show(w)
	var p = Plain.at(7)
	show(p)
	var all = Words from [Word.text("an element long enough to lie on the heap")]
	show(try all.get(0) otherwise panic("no element"))
	showElements(all)
	var held = WordHolder.full(Word.text("a payload long enough to lie on the heap"), mark: 1)
	showPayload(held)
	showPayload(held)
	var v = Word.text("boxed, and long enough to lie on the heap") as Counts
	print("{v}\n")
	print("{v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a word long enough to lie on the heap+
a word long enough to lie on the heap++
at 7
at 7
an element long enough to lie on the heap+
an element long enough to lie on the heap++
an element long enough to lie on the heap+++
now an element long enough to lie on the heap+++
an element long enough to lie on the heap++++
a payload long enough to lie on the heap+ 1
now a payload long enough to lie on the heap+
a payload long enough to lie on the heap++ 1
now a payload long enough to lie on the heap++
boxed, and long enough to lie on the heap+
boxed, and long enough to lie on the heap++
```

<!-- test: an-interface-value-read-between-changes -->
### Reads between changes through an interface value
Each call reads what the calls before it wrote.

```maxon
typealias Turns = int(0 to 1000)

interface Bumps
	function bump(mutates self)
	function read() returns Turns
end 'Bumps'

union Tally implements Bumps
	at(n Turns)
	none

	function bump(mutates self)
		match self 'm'
			at(mutates n) then n = try n + 1 otherwise panic("many")
			none then print("")
		end 'm'
	end 'bump'

	function read() returns Turns
		return match self 'r'
			at(n) gives n
			none gives 0
		end 'r'
	end 'read'
end 'Tally'

type Rig
	export var tally as Bumps

	static function create() returns Self
		return Self{tally: Tally.at(10)}
	end 'create'
end 'Rig'

function main() returns ExitCode
	var rig = Rig.create()
	var sum = 0 as Turns
	for _ in 0 upto 4 'loop'
		sum = try sum + rig.tally.read() otherwise panic("many")
		rig.tally.bump()
		sum = try sum + rig.tally.read() otherwise panic("many")
	end 'loop'
	print("{sum} {rig.tally.read()}\n")
	var t = Tally.at(1) as Bumps
	print("{t.read()}\n")
	t.bump()
	print("{t.read()}\n")
	match try t as Tally otherwise panic("no tally") 'm'
		at(n) then print("cast {n}\n")
		none then print("none\n")
	end 'm'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
96 14
1
2
cast 2
```

<!-- test: self-given-by-address-while-it-is-replaced -->
### `self` given by address while a call replaces its payload
A `mutates self` method is given the place, so a later argument that replaces the payload is what it sees.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Holder
	one(p Port)
	none

	function renew(mutates self) returns Turns
		match self 'm'
			one(mutates p) then p = Port.create("{p.name}+")
			none then print("")
		end 'm'
		return 1
	end 'renew'

	function show(mutates self, n Turns)
		match self 'm'
			one(p) then print("{p.name} {n}\n")
			none then print("none {n}\n")
		end 'm'
	end 'show'

	function both(mutates self)
		self.show(self.renew())
	end 'both'
end 'Holder'

function main() returns ExitCode
	var h = Holder.one(Port.create("the first port name, long enough for the heap"))
	h.both()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the first port name, long enough for the heap+ 1
```

<!-- test: a-shedding-policy-held-as-a-String -->
### A shedding policy that is a union held as a String
The `shed` of a policy that takes `self` by address is given the field of the service that holds it.

```maxon
export typealias Amount = int(0 to 1000000)

union Tag implements SheddingPolicy with Sampler.Message
	text(s String)
	off

	static function admit(arrival Arrival, message Sampler.Message) returns Admission
		return Admission.queue
	end 'admit'

	function shed(mutates self, pending PendingView with Sampler.Message)
		match self 'keep'
			text(mutates s) then grow(s)
			off then print("off\n")
		end 'keep'
	end 'shed'
end 'Tag'

function grow(mutates s String)
	s = "{s}+"
end 'grow'

service Sampler has stopPolicy Drain
	var keep as Tag
	var handled as Amount

	static function create() returns Self
		return Self{keep: Tag.text("a policy text that lies on the heap, x"), handled: 0}
	end 'create'

	export function sample(mutates self, n Amount) has backlogPolicy self.keep
		self.handled = try self.handled + n otherwise 0
	end 'sample'

	export function report() returns Amount
		return self.handled
	end 'report'
end 'Sampler'

function main() returns ExitCode
	let s = spawn Sampler.create()
	for _ in 1 to 3000 'send'
		try s.sample(1) otherwise ignore
	end 'send'
	let n = try await s.report() otherwise 0
	print("{n}\n")
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3000
```

<!-- test: error.a-generic-union-lends-self-to-be-changed -->
### `self` lent to be changed by an instance of a generic union
A `self` taken by address has a place, which is still not lent: only one held in place is.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var opened as Turns

	static function create() returns Self
		return Self{opened: 0}
	end 'create'
end 'Port'

union Slot uses T where T implements Droppable
	full(value T)
	empty

	function me(mutates self) returns borrowed Self
		return self
	end 'me'

	function show()
		match self 'm'
			full(_) then print("full\n")
			empty then print("empty\n")
		end 'm'
	end 'show'
end 'Slot'

typealias PortSlot = Slot with Port

function main() returns ExitCode
	var s = PortSlot.full(Port.create())
	s.me().show()
	return 0
end 'main'
```
```maxoncstderr
error E9000: specs/match-mutates/error.a-generic-union-lends-self-to-be-changed.maxon:17:10: 'me' lends 'self' to be changed, which is not supported for a 'Slot with Port': only a record held in place, one with no destructor whose fields are all scalars or such records, is lent as 'self'; return a field or an element of 'self', or make the change in 'me'
```

<!-- test: error.self-held-by-value-while-it-is-replaced -->
### `self` read by value while a call replaces its payload
A union with no box is one value, which a `let self` method is given as it was read, so nothing replaces it until the call has run.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Port'

union Holder
	one(p Port)
	none

	function renew(mutates self) returns Turns
		match self 'm'
			one(mutates p) then p = Port.create("a new port name, long enough for the heap")
			none then print("")
		end 'm'
		return 1
	end 'renew'

	function show(n Turns)
		match self 'm'
			one(p) then print("{p.name} {n}\n")
			none then print("none {n}\n")
		end 'm'
	end 'show'

	function both(mutates self)
		self.show(self.renew())
	end 'both'
end 'Holder'

function main() returns ExitCode
	var h = Holder.one(Port.create("the first port name, long enough for the heap"))
	h.both()
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.self-held-by-value-while-it-is-replaced.maxon:32:13: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.clone()', or compute this first into a variable
```

<!-- test: error.self-replaced-while-a-function-value-reads-it -->
### `self` replaced while a function value reads it
A method replaces what a union's `self` holds, so a function value that reads `self` holds it, whichever way the union is
held, through an interface's extension and for the `advance` of a `for` too. A String's is held as well.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'

	function held(mutates self) returns String
		let read = function() gives self.label()
		self.renew()
		return read()
	end 'held'
end 'Maybe'

union Text
	text(s String)
	none

	function renew(mutates self)
		match self 'm'
			text(mutates s) then s = "{s}, and more"
			none then print("")
		end 'm'
	end 'renew'

	function held(mutates self) returns String
		let read = function() gives self.name.clone()
		self.renew()
		return read()
	end 'held'
end 'Text'

union Either
	left(p Port)
	right(p Port)

	function renew(mutates self)
		match self 'm'
			left(mutates p) then p = Port.create("renewed")
			right(mutates p) then p = Port.create("renewed")
		end 'm'
	end 'renew'

	function held(mutates self) returns String
		let read = function() gives self.name.clone()
		self.renew()
		return read()
	end 'held'
end 'Either'

union Boxed
	pair(p Port, n Turns)
	none

	function renew(mutates self)
		match self 'm'
			pair(mutates p, _) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function held(mutates self) returns String
		let read = function() gives self.name.clone()
		self.renew()
		return read()
	end 'held'
end 'Boxed'

interface Renewable
	function renew(mutates self)
	function label() returns String
end 'Renewable'

extension Renewable
	function heldHere(mutates self) returns String
		let read = function() gives self.label()
		self.renew()
		return read()
	end 'heldHere'
end 'Renewable'

union Cursor
	at(p Port)
	done

	function current() returns String
		return match self 'c'
			at(p) gives p.label()
			done gives "done"
		end 'c'
	end 'current'

	function advance(mutates self) throws IterationError
		match self 'a'
			at(mutates p) then p = Port.create("next")
			done then throw IterationError.exhausted
		end 'a'
	end 'advance'

	function held(mutates self) returns String
		let read = function() gives self.current()
		for text in self 'each'
			print("{text}\n")
			break
		end 'each'
		return read()
	end 'held'
end 'Cursor'

extension String
	function same(mutates self) returns ByteCount
		return self.byteLength()
	end 'same'

	function heldHere(mutates self) returns ByteCount
		let read = function() gives self.byteLength()
		_ = self.same()
		return read()
	end 'heldHere'
end 'String'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:41:3: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:59:3: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:77:3: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:95:3: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:108:3: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:133:15: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.self-replaced-while-a-function-value-reads-it.maxon:148:7: 'self' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
```

<!-- test: error.self-held-by-a-call-that-replaces-it -->
### `self` held by a call whose later argument replaces it
A call that reads a union's `self`, as its receiver or as an argument, holds what `self` held when it was evaluated.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

interface Renewable
	function renewed(mutates self) returns Turns
	function label() returns String
end 'Renewable'

extension Maybe
	function after(n Turns) returns String
		return "{self.label()} {n}"
	end 'after'

	function receiver(mutates self) returns String
		return self.after(self.renewed())
	end 'receiver'

	function argument(mutates self) returns String
		return both(self, n: self.renewed())
	end 'argument'
end 'Maybe'

extension Renewable
	function through(n Turns) returns String
		return "{self.label()} {n}"
	end 'through'

	function receiverHere(mutates self) returns String
		return self.through(self.renewed())
	end 'receiverHere'
end 'Renewable'

function both(m Maybe, n Turns) returns String
	return "{m.label()} {n}"
end 'both'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.self-held-by-a-call-that-replaces-it.maxon:56:21: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.clone()', or compute this first into a variable
error E3186: specs/match-mutates/error.self-held-by-a-call-that-replaces-it.maxon:60:24: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; pass a copy: 'self.clone()', or compute this first into a variable
error E3186: specs/match-mutates/error.self-held-by-a-call-that-replaces-it.maxon:70:23: 'self' is borrowed by the argument 'self', which the enclosing call holds while this runs; 'Self' cannot be copied (the type parameter 'Self' is not known to be Copyable); add the bound 'where Self implements Copyable', then pass a copy: 'self.clone()', or compute this first into a variable
```

<!-- test: error.self-used-while-a-mutating-closure-changes-it -->
### `self` used while a mutating closure changes it
A mutating closure that lives changes `self` whenever it is called, so nothing else uses `self`, written out or by a bare
field.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

typealias Change = function() returns Turns mutates captures

type Rig
	export var m as Maybe

	static function create() returns Self
		return Self{m: Maybe.some(Port.create("first"))}
	end 'create'

	function replace(mutates self) returns Turns
		self.m = Maybe.some(Port.create("second"))
		return 1
	end 'replace'

	function subject(mutates self) returns String
		var change = (function() gives self.replace()) as Change
		return match self.m 'm'
			some(p) gives "{change()} {p.label()}"
			none gives "none"
		end 'm'
	end 'subject'

	function bare(mutates self) returns String
		var change = (function() gives self.replace()) as Change
		return match m 'm'
			some(p) gives "{change()} {p.label()}"
			none gives "none"
		end 'm'
	end 'bare'

	function whole(mutates self) returns String
		var change = (function() gives self.replace()) as Change
		return run(change, rig: self)
	end 'whole'

	function argument(mutates self) returns String
		return runOn((function() gives self.replace()) as Change, m: self.m)
	end 'argument'
end 'Rig'

function run(mutates change Change, rig Rig) returns String
	return runOn(change, m: rig.m)
end 'run'

function runOn(mutates change Change, m Maybe) returns String
	return match m 'm'
		some(p) gives "{change()} {p.label()}"
		none gives "none"
	end 'm'
end 'runOn'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.self-used-while-a-mutating-closure-changes-it.maxon:61:16: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/match-mutates/error.self-used-while-a-mutating-closure-changes-it.maxon:69:16: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/match-mutates/error.self-used-while-a-mutating-closure-changes-it.maxon:77:27: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/match-mutates/error.self-used-while-a-mutating-closure-changes-it.maxon:81:64: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
```

<!-- test: self-that-no-method-replaces -->
### `self` that stays where it is
A record and an `Array` stay where they are while their parts change, so a function value or a call that reads `self` sees
the change. A method that mutates a union reads what its arguments left in `self`.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

extension Port
	function waited(mutates self) returns Turns
		self.name = "changed, long enough to lie on the heap"
		self.wait()
		return self.turns
	end 'waited'

	function after(n Turns) returns String
		return "{self.label()} {n}"
	end 'after'

	function all(mutates self)
		let read = function() gives self.label()
		self.wait()
		print("{read()}\n")
		print("{show(function() gives self.label(), n: self.waited())}\n")
		print("{self.after(self.waited())}\n")
		print("{both(self, n: self.waited())}\n")
	end 'all'
end 'Port'

typealias Label = function() returns String

function show(read Label, n Turns) returns String
	return "{read()} {n}"
end 'show'

function both(p Port, n Turns) returns String
	return "{p.label()} {n}"
end 'both'

extension Array where Element implements Droppable
	function emptied(mutates self) returns Count
		let read = function() gives self.count()
		self.clear()
		return read()
	end 'emptied'
end 'Array'

extension Maybe
	function renewAfter(mutates self, n Turns) returns String
		let was = self.label()
		self.renew()
		return "{was}, then {self.label()} {n}"
	end 'renewAfter'

	function twice(mutates self) returns String
		return self.renewAfter(self.renewed())
	end 'twice'
end 'Maybe'

function main() returns ExitCode
	var p = Port.create("a port")
	p.all()
	var ps = [Port.create("a"), Port.create("b")]
	print("{ps.emptied()}\n")
	var m = Maybe.some(Port.create("a payload"))
	print("{m.twice()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a port, long enough to lie on the heap/1
changed, long enough to lie on the heap/2 2
changed, long enough to lie on the heap/3 3
changed, long enough to lie on the heap/4 4
0
renewed, long enough to lie on the heap/0, then renewed, long enough to lie on the heap/0 1
```

<!-- test: error.a-binding-replaced-while-a-closure-reads-it -->
### A `mutates` binding replaced while a closure reads it
A closure argument that reads the binding holds it while the arguments after it run.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

typealias Label = function() returns String

typealias Held = Slot with Maybe

union Text
	text(s String)
	none
end 'Text'

function show(read Label, n Turns) returns String
	return "{read()} {n}"
end 'show'

function beside(read Label, p Port) returns String
	return "{read()} {p.label()}"
end 'beside'

function renewPort(mutates p Port) returns Turns
	p = Port.create("renewed")
	return 1
end 'renewPort'

function renewText(mutates s String) returns Turns
	s = "renewed, long enough to lie on the heap"
	return 1
end 'renewText'

function changeAll(mutates m Maybe, mutates t Text, mutates h Held)
	match m 'passed'
		some(mutates p) then print(show(function() gives p.label(), n: renewPort(p)))
		none then print("")
	end 'passed'
	match m 'exchanged'
		some(mutates p) then print(beside(function() gives p.label(), p: exchange(p, value: Port.create("new"))))
		none then print("")
	end 'exchanged'
	match t 'text'
		text(mutates s) then print(show(function() gives s.clone(), n: renewText(s)))
		none then print("")
	end 'text'
	match h 'method'
		held(mutates inner) then print(show(function() gives inner.label(), n: inner.renewed()))
		free then print("")
	end 'method'
	match h 'again'
		held(mutates inner) then print(show(function() gives inner.label(), n: match inner 'inner'
			some(mutates p) gives renewPort(p)
			none gives 0 as Turns
		end 'inner'))
		free then print("")
	end 'again'
end 'changeAll'

function main() returns ExitCode
	return 0
end 'main'

union Slot uses T
	held(value T)
	free
end 'Slot'
```
```maxoncstderr
error E3186: specs/match-mutates/error.a-binding-replaced-while-a-closure-reads-it.maxon:74:76: 'p' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
error E3186: specs/match-mutates/error.a-binding-replaced-while-a-closure-reads-it.maxon:78:77: 'p' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
error E3186: specs/match-mutates/error.a-binding-replaced-while-a-closure-reads-it.maxon:82:76: 's' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.a-binding-replaced-while-a-closure-reads-it.maxon:86:74: 'inner' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; replace it after the function value's scope ends
error E3186: specs/match-mutates/error.a-binding-replaced-while-a-closure-reads-it.maxon:91:9: 'inner' is borrowed by the closure passed to this call, which could read it while the arm changes a payload of it, so it cannot be lent to 'mutates' here; end the function value's scope before the match, or drop 'mutates'
```

<!-- test: a-part-of-a-binding-changed-while-a-closure-reads-it -->
### A part of a `mutates` binding changed while a closure reads it
The closure reads the parts when it is called. The other payload of the case is a place of its own.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

typealias Label = function() returns String

union Pair
	both(a Port, b Port)
	none
end 'Pair'

function show(read Label, n Turns) returns String
	return "{read()} {n}"
end 'show'

function rename(mutates name String) returns Turns
	name = "renamed, long enough to lie on the heap"
	return 1
end 'rename'

function replace(mutates p Port) returns Turns
	p = Port.create("replaced")
	return 2
end 'replace'

function main() returns ExitCode
	var pair = Pair.both(Port.create("a"), b: Port.create("b"))
	match pair 'part'
		both(mutates a, _) then print("{show(function() gives a.label(), n: rename(a.name))}\n")
		none then print("")
	end 'part'
	match pair 'sibling'
		both(mutates a, mutates b) then print("{show(function() gives a.label(), n: replace(b))}\n")
		none then print("")
	end 'sibling'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
renamed, long enough to lie on the heap/0 1
renamed, long enough to lie on the heap/0 2
```

<!-- test: a-field-assigned-beside-the-subject -->
### A field assigned beside the subject
An assignment uses the field it names, not what holds it, so a field beside the subject, or beside an array being
drained, is assigned whichever way it is written.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

typealias Ports = Array with Port

type Inner
	export var m as Maybe
	export var n as Turns
	export var p as Port

	static function create() returns Self
		return Self{m: Maybe.some(Port.create("held")), n: 0, p: Port.create("beside")}
	end 'create'
end 'Inner'

type Outer
	export var one as Inner
	export var two as Inner
	export var ports as Ports
	export var k as Turns

	static function create() returns Self
		return Self{one: Inner.create(), two: Inner.create(), ports: [Port.create("drained")], k: 0}
	end 'create'

	function assign(mutates self)
		match self.one.m 'nested'
			some(mutates p) then self.one.n = p.turns
			none then print("")
		end 'nested'
		match self.one.m 'bare'
			some(mutates p) then one.n = try p.turns + 1 otherwise 0
			none then print("")
		end 'bare'
		match self.one.m 'deeper'
			some(mutates p) then self.one.p.turns = p.turns
			none then print("")
		end 'deeper'
		match self.one.m 'replaced'
			some(mutates p) then self.one.p = Port.create("new beside {p.turns}")
			none then print("")
		end 'replaced'
		match self.one.m 'other'
			some(mutates p) then self.two = Inner.create()
			none then print("")
		end 'other'
		match self.one.m 'outer'
			some(mutates p) then self.k = 5
			none then print("")
		end 'outer'
		for port in self.ports.drain() 'drained'
			self.k = try self.k + 1 otherwise 0
			self.two.n = 7
			print("{port.label()}\n")
		end 'drained'
		print("{self.one.n} {self.one.p.label()} {self.two.n} {self.k}\n")
	end 'assign'
end 'Outer'

function assignTo(mutates outer Outer)
	match outer.one.m 'parameter'
		some(mutates p) then outer.one.n = 8
		none then print("")
	end 'parameter'
	var own = Inner.create()
	match own.m 'local'
		some(mutates p) then own.n = 9
		none then print("")
	end 'local'
	for port in outer.ports.drain() 'drained'
		outer.k = 10
		print("{port.label()}\n")
	end 'drained'
	print("{outer.one.n} {own.n} {outer.k}\n")
end 'assignTo'

function main() returns ExitCode
	var outer = Outer.create()
	outer.assign()
	assignTo(outer)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
drained, long enough to lie on the heap/0
1 new beside 0, long enough to lie on the heap/0 7 6
8 9 6
```

<!-- test: error.what-holds-the-subject-assigned -->
### The subject, or what holds it, assigned
Each assignment is refused once.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

typealias Ports = Array with Port

type Inner
	export var m as Maybe
	export var n as Turns

	static function create() returns Self
		return Self{m: Maybe.none, n: 0}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner
	export var ports as Ports

	static function create() returns Self
		return Self{inner: Inner.create(), ports: Ports.create(0)}
	end 'create'

	function assign(mutates self)
		match self.inner.m 'subject'
			some(mutates p) then self.inner.m = Maybe.none
			none then print("")
		end 'subject'
		match self.inner.m 'holder'
			some(mutates p) then self.inner = Inner.create()
			none then print("")
		end 'holder'
		match self.inner.m 'bare'
			some(mutates p) then inner.m = Maybe.none
			none then print("")
		end 'bare'
		for port in self.ports.drain() 'drained'
			self.ports = Ports.create(0)
		end 'drained'
	end 'assign'
end 'Outer'

function assignTo(mutates outer Outer)
	match outer.inner.m 'subject'
		some(mutates p) then outer.inner.m = Maybe.none
		none then print("")
	end 'subject'
	match outer.inner.m 'holder'
		some(mutates p) then outer.inner = Inner.create()
		none then print("")
	end 'holder'
end 'assignTo'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:66:25: 'self.inner.m' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'self.inner.m' cannot be used here; reach the payload through the binding, or use 'self.inner.m' after the match
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:70:30: 'self.inner.m' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'self.inner' cannot be used here; reach the payload through the binding, or use 'self.inner' after the match
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:74:25: 'self.inner.m' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'self.inner.m' cannot be used here; reach the payload through the binding, or use 'self.inner.m' after the match
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:78:9: 'self.ports' is drained by the enclosing loop over 'self.ports.drain()', which moves its elements out while the body runs, so 'self.ports' cannot be used here; use it after the loop
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:85:24: 'outer.inner.m' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'outer.inner.m' cannot be used here; reach the payload through the binding, or use 'outer.inner.m' after the match
error E3186: specs/match-mutates/error.what-holds-the-subject-assigned.maxon:89:24: 'outer.inner.m' is lent to a 'mutates' binding of the enclosing match, which may change its payload in place while the arm runs, so 'outer.inner' cannot be used here; reach the payload through the binding, or use 'outer.inner' after the match
```

<!-- test: error.a-change-that-the-marker-would-not-make-legal -->
### A change that the marker would not make legal
The marker is offered where the marked program checks: not where a `let` that the subject lends to is read after the
change, on the next pass of a loop too, or where the change is made beside a use that holds the binding. It is offered where a
coroutine that the arm awaits makes the change.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

union Maybe
	some(p Port)
	none

	function renew(mutates self)
		match self 'm'
			some(mutates p) then p = Port.create("renewed")
			none then print("")
		end 'm'
	end 'renew'

	function renewed(mutates self) returns Turns
		self.renew()
		return 1
	end 'renewed'

	function label() returns String
		return match self 'm'
			some(p) gives p.label()
			none gives "none"
		end 'm'
	end 'label'
end 'Maybe'

typealias Maybes = Array with Maybe

typealias Label = function() returns String

function readLater(mutates ms Maybes)
	let first = try ms.get(0) otherwise panic("empty")
	match try ms.get(1) otherwise panic("one") 'm'
		some(p) then p.wait()
		none then print("")
	end 'm'
	print(first.label())
end 'readLater'

function readByAClosure(mutates ms Maybes)
	let first = try ms.get(0) otherwise panic("empty")
	match try ms.get(1) otherwise panic("one") 'm'
		some(p) then p.wait()
		none then print("")
	end 'm'
	let read = function() gives first.label()
	print(read())
end 'readByAClosure'

function readOnTheNextPass(mutates ms Maybes)
	let first = try ms.get(0) otherwise panic("empty")
	for i in 0 upto 2 'passes'
		print("{i} {first.label()}")
		match try ms.get(1) otherwise panic("one") 'm'
			some(p) then p.wait()
			none then print("")
		end 'm'
	end 'passes'
end 'readOnTheNextPass'

function held(mutates m Maybe)
	match m 'argument'
		some(p) then print(both(p, n: renewed(p)))
		none then print("")
	end 'argument'
	match m 'closure'
		some(p) then print(show(function() gives p.label(), n: renewed(p)))
		none then print("")
	end 'closure'
	match m 'coroutine'
		some(p) then _ = await async renewed(p)
		none then print("")
	end 'coroutine'
end 'held'

function offered(mutates ms Maybes)
	for i in 0 upto 2 'passes'
		let first = try ms.get(0) otherwise panic("empty")
		print("{i} {first.label()}")
		match try ms.get(1) otherwise panic("one") 'm'
			some(p) then p.wait()
			none then print("")
		end 'm'
	end 'passes'
end 'offered'

function both(p Port, n Turns) returns String
	return "{p.label()} {n}"
end 'both'

function show(read Label, n Turns) returns String
	return "{read()} {n}"
end 'show'

function renewed(mutates p Port) returns Turns
	p = Port.create("renewed")
	return 1
end 'renewed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:52:16: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:61:16: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:73:17: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:81:41: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:85:66: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:89:40: 'p' cannot be changed because 'p' is bound without 'mutates', which only reads the payload; write 'mutates p' in the pattern to change the payload in place
error E2013: specs/match-mutates/error.a-change-that-the-marker-would-not-make-legal.maxon:99:17: 'p' cannot be changed because 'p' is bound without 'mutates', which only reads the payload; write 'mutates p' in the pattern to change the payload in place
```

<!-- test: error.a-module-level-let-subject -->
### A module-level `let` subject
A module-level `let` is a value that no function changes, as is a part of it and an array of it that a `for mutates` walks.

```maxon
typealias Turns = int(0 to 1000)

typealias Counts = Array with Turns

union Host
	count(n Turns)
	closed
end 'Host'

type Rig
	export var host as Host

	static let Usual = Host.count(2)

	static function create(consumes host Host) returns Self
		return Self{host: host}
	end 'create'
end 'Rig'

let first = Host.count(1)

let rig = Rig.create(Host.count(1))

let counts = [1 as Turns, 2]

function change()
	match first 'name'
		count(mutates n) then n = 1
		closed then print("")
	end 'name'
	match rig.host 'field'
		count(mutates n) then n = 1
		closed then print("")
	end 'field'
	match Rig.Usual 'static'
		count(mutates n) then n = 1
		closed then print("")
	end 'static'
	for mutates n in counts 'each'
		print("{n}")
	end 'each'
end 'change'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-module-level-let-subject.maxon:29:9: 'first' is a module-level let, so 'mutates' cannot change its payload; bind a copy to a 'var' and match that, or drop 'mutates'
error E2013: specs/match-mutates/error.a-module-level-let-subject.maxon:33:9: 'rig' is a module-level let, so 'mutates' cannot change its payload; bind a copy to a 'var' and match that, or drop 'mutates'
error E2013: specs/match-mutates/error.a-module-level-let-subject.maxon:37:9: 'Usual' is a module-level let, so 'mutates' cannot change its payload; bind a copy to a 'var' and match that, or drop 'mutates'
error E2013: specs/match-mutates/error.a-module-level-let-subject.maxon:40:19: 'counts' is a module-level let, so 'for mutates' cannot change its elements; bind a copy to a 'var' and walk that, or drop 'mutates'
```

<!-- test: error.a-lent-scalar-that-a-closure-changes -->
### A scalar that a mutating closure changes
A closure copies a scalar, so a write there would be lost: a mutating closure only reads a scalar that is lent to be
changed, by a match or a loop, as it only reads a lent record.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String
	export var turns as Turns

	static function create(name String) returns Self
		return Self{name: "{name}, long enough to lie on the heap", turns: 0}
	end 'create'

	function wait(mutates self)
		self.turns = try self.turns + 1 otherwise panic("many")
	end 'wait'

	function label() returns String
		return "{self.name}/{self.turns}"
	end 'label'
end 'Port'

typealias Change = function() returns Turns mutates captures

typealias Counts = Array with Turns

union Host
	count(n Turns)
	port(p Port)
	closed
end 'Host'

function raise(mutates n Turns) returns Turns
	n = try n + 1 otherwise panic("many")
	return n
end 'raise'

function waited(mutates p Port) returns Turns
	p.wait()
	return p.turns
end 'waited'

function twice(mutates change Change) returns Turns
	return try change() + change() otherwise panic("many")
end 'twice'

function change(mutates host Host, mutates counts Counts)
	match host 'host'
		count(mutates n) then _ = twice((function() gives raise(n)) as Change)
		port(mutates p) then _ = twice((function() gives waited(p)) as Change)
		closed then print("")
	end 'host'
	for mutates n in counts 'each'
		_ = twice((function() gives raise(n)) as Change)
	end 'each'
	parallel n in counts 'atOnce'
		_ = twice((function() gives raise(n)) as Change)
	end 'atOnce'
	for mutates n in counts 'nested'
		_ = twice((function() gives twice((function() gives raise(n)) as Change)) as Change)
	end 'nested'
end 'change'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/match-mutates/error.a-lent-scalar-that-a-closure-changes.maxon:47:59: 'n' is borrowed where the closure captures it, so even a closure that mutates its captures only reads it; a mutating closure changes what it owns, a 'var', a 'mutates' parameter or 'mutates self'
error E2013: specs/match-mutates/error.a-lent-scalar-that-a-closure-changes.maxon:48:59: 'p' is borrowed where the closure captures it, so even a closure that mutates its captures only reads it; a mutating closure changes what it owns, a 'var', a 'mutates' parameter or 'mutates self'
error E2013: specs/match-mutates/error.a-lent-scalar-that-a-closure-changes.maxon:52:37: 'n' is borrowed where the closure captures it, so even a closure that mutates its captures only reads it; a mutating closure changes what it owns, a 'var', a 'mutates' parameter or 'mutates self'
error E2013: specs/match-mutates/error.a-lent-scalar-that-a-closure-changes.maxon:55:37: 'n' is borrowed where the closure captures it, so even a closure that mutates its captures only reads it; a mutating closure changes what it owns, a 'var', a 'mutates' parameter or 'mutates self'
error E2013: specs/match-mutates/error.a-lent-scalar-that-a-closure-changes.maxon:58:61: 'n' is borrowed where the closure captures it, so even a closure that mutates its captures only reads it; a mutating closure changes what it owns, a 'var', a 'mutates' parameter or 'mutates self'
```

<!-- test: a-lent-scalar-that-a-closure-reads -->
### A lent scalar that a closure reads
A closure holds a copy of the scalar, a mutating one too, and the binding goes on being changed. A scalar that is bound
without `mutates` is a copy already, which a mutating closure owns and changes.

```maxon
typealias Turns = int(0 to 1000)

typealias Read = function() returns Turns

typealias Change = function() returns Turns mutates captures

typealias Counts = Array with Turns

union Host
	count(n Turns)
	closed

	function value() returns Turns
		return match self 'm'
			count(n) gives n
			closed gives 0
		end 'm'
	end 'value'
end 'Host'

function raise(mutates n Turns) returns Turns
	n = try n + 1 otherwise panic("many")
	return n
end 'raise'

function readAfter(read Read, n Turns) returns Turns
	return try read() * 100 + n otherwise panic("many")
end 'readAfter'

function twice(mutates change Change) returns Turns
	return try change() + change() otherwise panic("many")
end 'twice'

function main() returns ExitCode
	var host = Host.count(3)
	match host 'copied'
		count(mutates n) then print("{readAfter(function() gives n, n: raise(n))}\n")
		closed then print("")
	end 'copied'
	match host 'mutating'
		count(mutates n) then print("{twice((function() gives n) as Change)}\n")
		closed then print("")
	end 'mutating'
	match host 'unmarked'
		count(n) then print("{twice((function() gives raise(n)) as Change)}\n")
		closed then print("")
	end 'unmarked'
	print("{host.value()}\n")
	var counts = [1 as Turns, 2]
	for mutates n in counts 'each'
		let read = function() gives n
		n = 9
		print("{read()} {n}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
304
8
11
4
1 9
2 9
```

<!-- test: self-passed-by-address-beside-a-call-that-replaces-it -->
### `self` passed to a `mutates self` method beside a call that replaces it
A receiver that a `mutates self` method takes is the place of `self`, so the method reads what a later argument left there,
though it changes nothing itself.
```maxon
typealias Turns = int(0 to 1000)

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: "{name} which is long enough for the heap"}
	end 'create'
end 'Port'

union Slot
	held(p Port)
	empty

	function renew(mutates self) returns Turns
		match self 'm'
			held(mutates p) then p = Port.create("renewed")
			empty then print("")
		end 'm'
		return 1
	end 'renew'

	function peek(mutates self, n Turns) returns String
		return match self 'm'
			held(p) gives "{p.name} {n}"
			empty gives "empty {n}"
		end 'm'
	end 'peek'

	function go(mutates self) returns String
		return self.peek(self.renew())
	end 'go'
end 'Slot'

function main() returns ExitCode
	var slot = Slot.held(Port.create("first"))
	print("{slot.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
renewed which is long enough for the heap 1
```

<!-- test: an-interface-value-lent-to-change -->
### An interface value lent to change
The payload that a marked binding is lent, and the element a `for mutates` is, may be an interface value: a method through
it changes the union in its box, where the subject and the array read it afterwards.
```maxon
typealias Turns = int(0 to 1000)

interface Changes
	function change(mutates self) returns Turns

	function text() returns String
end 'Changes'

union Word implements Changes
	some(s String)
	none

	function change(mutates self) returns Turns
		match self 'm'
			some(mutates s) then s = "{s} and more of it on the heap"
			none then print("")
		end 'm'
		return 1
	end 'change'

	function text() returns String
		return match self 'm'
			some(s) gives s.clone()
			none gives "none"
		end 'm'
	end 'text'
end 'Word'

typealias Items = Array with Changes

union Held
	one(item Changes)
	two(left Changes, right Changes)
	empty
end 'Held'

function changeIt(mutates item Changes) returns Turns
	return item.change()
end 'changeIt'

function main() returns ExitCode
	var items = Items.create(0)
	items.push(Word.some("first long enough for the heap") as Changes)
	items.push(Word.none as Changes)
	for mutates item in items 'each'
		print("{item.change()} {changeIt(item)} {item.text()}\n")
	end 'each'
	for item in items 'after'
		print("{item.text()}\n")
	end 'after'
	var held = Held.two(Word.some("left") as Changes, right: Word.some("right") as Changes)
	match held 'm'
		two(mutates left, mutates right) then print("{left.change()} {changeIt(right)} {left.text()} {right.text()}\n")
		one(mutates item) then item = Word.none as Changes
		empty then print("empty\n")
	end 'm'
	match held 'again'
		two(left, right) then print("{left.text()} | {right.text()}\n")
		one(item) then print("{item.text()}\n")
		empty then print("empty\n")
	end 'again'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 first long enough for the heap and more of it on the heap and more of it on the heap
1 1 none
first long enough for the heap and more of it on the heap and more of it on the heap
none
1 1 left and more of it on the heap right and more of it on the heap
left and more of it on the heap | right and more of it on the heap
```

<!-- test: error.a-lazy-method-of-a-generic-union-lends-self-to-be-changed -->
### `self` lent to be changed by a method with a `lazy` parameter
A method with a `lazy` parameter is copied into its calls, and is judged at each instance as any other: one error for both calls.

```maxon
typealias Turns = int(0 to 1000)

type Port
	export var opened as Turns

	static function create() returns Self
		return Self{opened: 0}
	end 'create'
end 'Port'

union Slot uses T where T implements Droppable
	full(value T)
	empty

	function me(mutates self, lazy note String) returns borrowed Self
		print(note)
		return self
	end 'me'

	function show()
		match self 'm'
			full(_) then print("full\n")
			empty then print("empty\n")
		end 'm'
	end 'show'
end 'Slot'

typealias PortSlot = Slot with Port

function main() returns ExitCode
	var s = PortSlot.full(Port.create())
	s.me("one\n").show()
	s.me("two\n").show()
	return 0
end 'main'
```
```maxoncstderr
error E9000: specs/match-mutates/error.a-lazy-method-of-a-generic-union-lends-self-to-be-changed.maxon:18:10: 'me' lends 'self' to be changed, which is not supported for a 'Slot with Port': only a record held in place, one with no destructor whose fields are all scalars or such records, is lent as 'self'; return a field or an element of 'self', or make the change in 'me'
```
