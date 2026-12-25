---
feature: linear-types
status: experimental
keywords: [linear, destructor, destructs, consumes, move, drop, E3919, E3918, E3102, E3900]
category: semantics
---

# Types with a destructor

## Documentation

A type with a destructor, a method whose receiver is `destructs self`, is **linear**: a value of it is ended only by
calling one of its destructors, which moves the receiver, and reading the receiver afterwards is `E3102`. A destructor
ends `self` where its body ends, and calling another destructor on `self` inside it, or inside a loop in it, moves it.

A linear value has no copy (`E3918`) and is never dropped (`E3919`). It is consumed exactly once on every path out of its
scope, `throw`s, early `return`s, `break`s, `continue`s and the failure of a `try` included, by a destructor call or by
being moved on: into a `consumes` parameter, a `return`, a `throw` or a message. A value dropped at the end of its scope,
assigned over, left in a temporary no statement takes, or moved on one path of a conditional, `try` or branch only is
`E3919`. A plain parameter only lends its argument, so the callee neither ends nor moves it (`E3900`): a function that
must end a linear value takes it `consumes`.

A record, tuple, array or union that holds a linear value is linear too and cannot be dropped. A container that drops what
it holds takes no such type argument (`E3017`), a constant cannot have such a type (`E3918`), an interface value cannot
hold one (`E3919`), and a closure that names one drops it when it ends (`E3919`). A coroutine started with `async` is not
given one (`E2015`).

A union with a linear payload is linear. `match consumes` over one binds the payload of every case that carries one to a
name and ends it in that arm, and a `default` arm cannot cover such a case. An assignment to a variable of such a union
drops what it holds, whichever case that is, so the variable is refilled only after the union moved. A failed send hands a
linear argument back in `serviceStopped`, and the handler must end it.

A wait returns to the frame that waits, so a linear value may be live across an `await`, a send that waits or a call
through an interface that waits; it is ended on every path afterwards.

## Tests

<!-- test: a-finalizer-ends-the-value-and-every-branch-consumes-it -->
`fin` is a finalizer: it takes `consuming self`, and `destruct self` ends the value. Every path of `branches` and `viaReturn` consumes its `Resp` once, by a finalizer call or by handing it to a function that takes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function use(consumes r Resp)
	print("use {r.peek()}\n")
	r.fin()
end 'use'

function branches(consumes r Resp, flag bool)
	if flag 'a'
		r.fin()
	end 'a' else 'b'
		use(r)
	end 'b'
end 'branches'

function viaReturn(consumes r Resp, flag bool) returns Code
	if flag 'a'
		let c = r.peek()
		r.fin()
		return c
	end 'a'
	r.fin()
	return 0
end 'viaReturn'

function main() returns ExitCode
	let r = Resp.create(1)
	print("peek {r.peek()}\n")
	r.fin()
	let q = Resp.create(2)
	use(q)
	branches(Resp.create(3), flag: true)
	branches(Resp.create(4), flag: false)
	print("{viaReturn(Resp.create(5), flag: true)}\n")
	return 0
end 'main'
```
```stdout
peek 1
fin 1
use 2
fin 2
fin 3
use 4
fin 4
fin 5
5
```
```exitcode
0
```

<!-- test: a-linear-value-moves-through-calls-returns-and-a-loop-body -->
A function that returns a linear value hands it on, and a loop body that makes and consumes one per iteration is accepted.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Code) returns Resp
	return Resp.create(code)
end 'make'

function pass(consumes r Resp) returns Resp
	return r
end 'pass'

function main() returns ExitCode
	let a = make(1)
	let b = pass(a)
	b.fin()
	var count = 0 as Code
	while count < 2 'loop'
		let r = make(count)
		r.fin()
		count = count + 1
	end 'loop'
	return 0
end 'main'
```
```stdout
fin 1
fin 0
fin 1
```
```exitcode
0
```

<!-- test: a-handler-consumes-the-value-a-try-body-refilled -->
`r` is consumed before the block, refilled inside it, and the handler sees the refill: the throwing `thrv(0)` comes after the refill, so the handler consumes the second `Resp`.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function thrv(c Code) returns Code throws Oops
	if c == 0 'zero'
		throw Oops.bad
	end 'zero'
	return c
end 'thrv'

function f()
	var r = Resp.create(1)
	r.fin()
	try 'blk'
		r = Resp.create(2)
		let c = thrv(0)
		print("{c}\n")
	end 'blk' otherwise (e) 'h'
		match e 'k'
			bad then r.fin()
		end 'k'
		return
	end 'h'
	r.fin()
end 'f'

function main() returns ExitCode
	f()
	return 0
end 'main'
```
```stdout
fin 1
fin 2
```
```exitcode
0
```

<!-- test: operands-bound-before-the-try-let-a-send-hand-the-value-back -->
The throwing operand is bound before the `Resp` exists and before the `try`, so no linear value is live at a throw point.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function thrv(c Code) returns Code throws Oops
	if c == 0 'zero'
		throw Oops.bad
	end 'zero'
	return c
end 'thrv'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp, extra Code)
		self.n = extra
		r.fin()
	end 'take'
end 'Sink'

function send(s Sink.handle) throws Oops
	let extra = try thrv(1)
	let r = Resp.create(extra)
	try s.take(r, extra: extra) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(back, _) then back.fin()
			cancelled(back, _) then back.fin()
		end 'why'
	end 'refused'
end 'send'

function main() returns ExitCode
	let s = spawn Sink.create()
	try send(s) otherwise ignore
	s.stop()
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-failed-send-hands-a-linear-argument-back-to-the-handler -->
The send queues `r`, which the service consumes. A failed send would carry it back in `mailboxFull` or `serviceStopped`, and each arm of the handler consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = try self.n + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	try s.take(r) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'why'
	end 'refused'
	s.stop()
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-linear-error-carries-its-value-to-the-handler -->
A union that carries a linear value is linear and may implement `Error`. `throw` and a propagating `try` move the value on, and the handler's `match` binds and consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Back implements Error
	refused(r Resp)
end 'Back'

function trySend(consumes r Resp, flag bool) throws Back
	if flag 'f'
		throw Back.refused(r)
	end 'f'
	r.fin()
end 'trySend'

function viaPropagate(consumes r Resp, flag bool) throws Back
	try trySend(r, flag: flag)
end 'viaPropagate'

function main() returns ExitCode
	let r = Resp.create(1)
	try trySend(r, flag: true) otherwise (e) 'h'
		match consumes e 'k'
			refused(back) then back.fin()
		end 'k'
	end 'h'
	let q = Resp.create(2)
	try viaPropagate(q, flag: true) otherwise (e) 'h2'
		match consumes e 'k2'
			refused(back) then back.fin()
		end 'k2'
	end 'h2'
	try viaPropagate(Resp.create(3), flag: false) otherwise (e) 'h3'
		match consumes e 'k3'
			refused(back) then back.fin()
		end 'k3'
	end 'h3'
	return 0
end 'main'
```
```stdout
fin 1
fin 2
fin 3
```
```exitcode
0
```

<!-- test: a-match-binds-and-consumes-the-linear-payload-of-a-union -->
A union with a linear payload is linear. The `some` arm binds the payload and consumes it, and the match consumes the union itself.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	settle(Maybe.some(Resp.create(1)))
	settle(Maybe.nothing)
	return 0
end 'main'
```
```stdout
fin 1
nothing
```
```exitcode
0
```

<!-- test: an-isolated-linear-variable-is-moved-by-the-function-that-consumes-it -->
An `isolated` linear variable handed to a parameter that takes it is moved, exactly as a plain one is.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function use(consumes r Resp)
	r.fin()
end 'use'

function main() returns ExitCode
	let r = Resp.create(1) as Resp
	use(r)
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-send-without-a-timeout-is-no-wait-for-a-live-linear-value -->
A send is no wait for a live linear value, so `r` stays live across it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	try s.bump() otherwise ignore
	r.fin()
	s.stop()
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-let-of-a-linear-value-moves-it -->
`let second = first` moves the linear value into `second`, which consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let first = Resp.create(1)
	let second = first
	second.fin()
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-linear-value-dropped-at-the-end-of-its-scope-is-refused -->
`r` holds a `Resp`, a type with a destructor, and the `return` would drop it: a `Resp` is ended only by calling one of its destructors.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	print("x\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:23:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-linear-value-left-by-an-early-return-is-refused -->
`f` takes `r` `consumes`, so the early `return` leaves it unended: a path out of the function that neither ends nor moves it is refused.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function f(consumes r Resp, flag bool) returns Code
	if flag 'early'
		return 1
	end 'early'
	r.fin()
	return 0
end 'f'

function main() returns ExitCode
	print("{f(Resp.create(1), flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:22:3: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-linear-value-left-by-a-throw-is-refused -->
`f` takes `r` `consumes`, and the `throw` leaves it unended.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function f(consumes r Resp, flag bool) throws Oops
	if flag 'early'
		throw Oops.bad
	end 'early'
	r.fin()
end 'f'

function main() returns ExitCode
	try f(Resp.create(1), flag: true) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:26:3: 'r' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-linear-value-left-by-a-propagating-try-is-refused -->
`f` takes `r` `consumes`, and the `try` that propagates the failure of `mayFail` leaves it unended.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function mayFail(flag bool) throws Oops
	if flag 'f'
		throw Oops.bad
	end 'f'
end 'mayFail'

function f(consumes r Resp, flag bool) throws Oops
	try mayFail(flag)
	r.fin()
end 'f'

function main() returns ExitCode
	try f(Resp.create(1), flag: true) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:31:6: 'r' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: overwriting-a-live-linear-variable-is-refused -->
Assigning to `r` while it holds a live `Resp` drops that value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	var r = Resp.create(1)
	r = Resp.create(2)
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:22:2: this assignment drops the value that 'r' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: reading-a-linear-value-after-its-finalizer-is-refused -->
A destructor call moves its receiver, so the receiver is not read afterwards.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	r.fin()
	print("{r.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:10: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: calling-a-finalizer-twice-is-refused -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	r.fin()
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/calling-a-finalizer-twice-is-refused.maxon:23:2: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: a-finalizer-called-twice-on-a-parameter-is-refused -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function settle(consumes r Resp)
	r.fin()
	r.fin()
end 'settle'

function main() returns ExitCode
	settle(Resp.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-finalizer-called-twice-on-a-parameter-is-refused.maxon:22:2: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: a-linear-value-consumed-in-a-loop-body-is-refused -->
A destructor call in a loop body moves the receiver on the first lap, so the next lap reads a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	for i in 0 upto 2 'loop'
		r.fin()
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: a-let-of-a-linear-value-moves-it-and-the-source-is-refused -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let first = Resp.create(1)
	let second = first
	first.fin()
	second.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-let-of-a-linear-value-moves-it-and-the-source-is-refused.maxon:23:2: use of moved value 'first': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-linear-argument-always-moves-so-the-caller-cannot-read-it-again -->
A `consumes` parameter moves its argument, so the caller does not read it again; a plain parameter only lends it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function inspect(consumes r Resp) returns Code
	let c = r.peek()
	r.fin()
	return c
end 'inspect'

function main() returns ExitCode
	let r = Resp.create(2)
	print("{inspect(r)}\n")
	print("{r.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:10: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: a-consumes-self-method-on-a-type-with-no-destructor-is-accepted -->
`consumes self` is a receiver mode of any method: a type without a destructor takes it as well, and the value is moved into the call.

```maxon
typealias Code = int(0 to 999)

type Plain
	var n as Code

	static function create(n Code) returns Self
		return Self{n: n}
	end 'create'

	function take(consumes self)
		print("{self.n}\n")
	end 'take'
end 'Plain'

function main() returns ExitCode
	Plain.create(4).take()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: a-method-that-does-not-take-consumes-self-cannot-consume-its-receiver -->
A method that does not take `consumes self` only lends its receiver, so calling a destructor on `self` there moves a borrowed value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type Cut
	var n as Code

	static function create(n Code) returns Self
		return Self{n: n}
	end 'create'
	function close(destructs self)
	end 'close'

	function closeAgain()
		self.close()
	end 'closeAgain'
end 'Cut'

function main() returns ExitCode
	let c = Cut.create(3)
	c.closeAgain()
	c.close()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:30:3: 'self' is borrowed, not owned, so it cannot be moved into a destructor; 'Cut' cannot be copied ('Cut' has a destructor), so move the whole value instead of copying it
```

<!-- test: a-linear-value-cannot-be-cloned -->
A value with a destructor has no copy.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	let c = r.clone()
	c.fin()
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:22:12: a value of 'Resp' cannot be copied: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or move the value instead of copying it
```

<!-- test: a-record-holding-a-linear-value-cannot-be-dropped -->
A record that holds a `Resp` in a field has a destructor's obligation too: it cannot be dropped, so the `return` of `main` is refused while `h` is held.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type Holder
	var r as Resp
	var n as Code

	static function create(consumes r Resp, n Code) returns Self
		return Self{r: r, n: n}
	end 'create'

	function show() returns Code
		return self.n
	end 'show'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Resp.create(1), n: 2)
	print("{h.show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:36:2: 'h' still holds its value at this 'return', which drops it, but 'Holder' cannot be dropped ('Holder' holds 'Resp' in its field 'r'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-record-holding-a-union-with-a-linear-payload-cannot-be-dropped -->
A record that holds a union with a `Resp` payload cannot be dropped either, whichever case the field holds.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

type Holder
	var slot as Maybe

	static function create() returns Self
		return Self{slot: Maybe.nothing}
	end 'create'

	function show() returns Code
		return 0
	end 'show'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	print("{h.show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:40:2: 'h' still holds its value at this 'return', which drops it, but 'Holder' cannot be dropped ('Holder' holds 'Maybe' in its field 'slot'; 'Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: an-array-of-linear-values-cannot-be-dropped -->
An `Array with Resp` holds values that cannot be dropped, so the array cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias RespArray = Array with Resp

function main() returns ExitCode
	let items = RespArray.create(0)
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/linear-types/an-array-of-linear-values-cannot-be-dropped.maxon:25:2: 'items' still holds its value at this 'return', which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: an-array-of-records-holding-linear-values-cannot-be-dropped -->
An array of records that hold a `Resp` cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias Boxes = Array with (Box with Resp)

function main() returns ExitCode
	let boxes = Boxes.create(0)
	print("{boxes.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/linear-types/an-array-of-records-holding-linear-values-cannot-be-dropped.maxon:33:2: 'boxes' still holds its value at this 'return', which drops it, but 'Array with (Box with Resp)' cannot be dropped ('Array with (Box with Resp)' holds 'Box with Resp' as its elements; 'Box with Resp' holds 'Resp' in its field 'item'; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: a-closure-cannot-capture-a-linear-value -->
A closure that names `r` owns it, and a closure drops what it owns, so the capture is refused.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	let show = function() gives r.peek()
	print("{show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/linear-types/a-closure-cannot-capture-a-linear-value.maxon:22:30: a closure drops what it owns, 'r' among it, but 'Resp' cannot be dropped ('Resp' has a destructor); copy what the closure reads of 'r' into a 'let' before it and capture that, or make the closure in a function that is lent 'r' by a parameter, which the closure borrows
```

<!-- test: a-tuple-holding-a-linear-value-cannot-be-dropped -->
A tuple that holds a `Resp` cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let pair = (Resp.create(1), 2)
	print("{pair.1}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:23:2: 'pair' still holds its value at this 'return', which drops it, but '(Resp, int(2 to 2))' cannot be dropped ('(Resp, int(2 to 2))' holds 'Resp' in its field '0'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: an-async-call-takes-no-linear-argument -->
A coroutine that cannot start would drop the value it was given, so a function taking a value that cannot be dropped is not started with `async`.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function finish(consumes r Resp)
	r.fin()
end 'finish'

function main() returns ExitCode
	let p = async finish(Resp.create(1))
	await p
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:25:10: `async finish(…)` gives the parameter 'r' a 'Resp', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

<!-- test: an-async-call-of-a-function-with-a-linear-result-hands-the-result-to-its-await -->
A function that returns a linear value may be called `async`: the promise is linear too, so it is awaited, and its await hands
the value on to be ended.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make() returns Resp
	return Resp.create(1)
end 'make'

function main() returns ExitCode
	let p = async make()
	let r = await p
	r.fin()
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-function-with-no-result-type-cannot-return-a-linear-value -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function leak(r Resp)
	return r
end 'leak'

function main() returns ExitCode
	leak(Resp.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/linear-types/a-function-with-no-result-type-cannot-return-a-linear-value.maxon:21:2: type mismatch: 'leak' declares no return type, so it cannot return a value
```

<!-- test: a-message-reply-that-is-a-linear-value-is-handed-to-its-await -->
A message may return a linear value: the promise of its reply is linear too, so it is awaited, and the await hands the value to
the green thread that ends it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Factory has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function make() returns Resp
		return Resp.create(self.n)
	end 'make'
end 'Factory'

function main() returns ExitCode
	let f = spawn Factory.create()
	let asked = try f.make() otherwise panic("sent")
	let r = await asked
	r.fin()
	f.stop()
	return 0
end 'main'
```
```stdout
fin 0
```
```exitcode
0
```

<!-- test: a-linear-value-passes-through-an-interface-method-that-consumes-it -->
An interface method may take a `consumes` parameter, so a value with a destructor passes through it and the implementation ends it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

interface Taker
	function take(consumes r Resp)
end 'Taker'

type Eater implements Taker
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function take(consumes r Resp)
		r.fin()
	end 'take'
end 'Eater'

function feed(t Taker, consumes r Resp)
	t.take(r)
end 'feed'

function main() returns ExitCode
	feed(Eater.create(), r: Resp.create(1))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fin 1
```

<!-- test: a-linear-value-may-be-live-across-an-await -->
A wait returns to the frame that waits, so a `Resp` held across an `await` is still ended afterwards.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function slow() returns Code
	sleep(1)
	return 1
end 'slow'

function main() returns ExitCode
	let r = Resp.create(1)
	let p = async slow()
	let c = await p
	print("{c}\n")
	r.fin()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
fin 1
```

<!-- test: a-linear-value-may-be-live-across-a-send-that-waits -->
A send that waits for its reply returns to the frame that sent it, so a `Resp` held across it is still ended afterwards.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self) returns Code
		self.n = 1
		return self.n
	end 'bump'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	let n = try await s.bump() otherwise 0
	print("{n}\n")
	r.fin()
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
fin 1
```

<!-- test: a-linear-temporary-may-be-live-across-an-await -->
A `Resp` built as an argument is held while a later argument awaits, and the callee ends it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function slow() returns Code
	sleep(1)
	return 1
end 'slow'

function use2(consumes r Resp, c Code)
	print("{c}\n")
	r.fin()
end 'use2'

function main() returns ExitCode
	let p = async slow()
	use2(Resp.create(1), c: await p)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
fin 1
```

<!-- test: a-linear-temporary-live-at-a-throw-point-is-refused -->
A `Resp` built as an argument is dropped when the `try` of a later argument fails.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function thrv(c Code) returns Code throws Oops
	if c == 0 'zero'
		throw Oops.bad
	end 'zero'
	return c
end 'thrv'

function use2(consumes r Resp, c Code)
	print("{c}\n")
	r.fin()
end 'use2'

function f() throws Oops
	use2(Resp.create(1), c: try thrv(1))
end 'f'

function main() returns ExitCode
	try f() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:37:12: a failure at line 37 would drop this value before what takes it runs, but 'Resp' cannot be dropped ('Resp' has a destructor); compute what can fail first, into a variable
```

<!-- test: a-linear-temporary-nobody-consumes-is-refused -->
A `Resp` built only to read a field is dropped when the statement ends, which a type with a destructor refuses.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	print("{Resp.create(1).peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:21:15: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-send-with-a-throwing-operand-while-a-linear-value-is-live-is-refused -->
A `try` inside a send's arguments handles one error type, so a send whose argument can also fail is refused while `r` is held.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

function thrv(c Code) returns Code throws Oops
	if c == 0 'zero'
		throw Oops.bad
	end 'zero'
	return c
end 'thrv'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp, extra Code)
		self.n = extra
		r.fin()
	end 'take'
end 'Sink'

function send(s Sink.handle, consumes r Resp) throws Oops
	try s.take(r, extra: try thrv(1)) otherwise (e) 'refused'
		match e 'why'
			serviceStopped(back, _) then back.fin()
		end 'why'
	end 'refused'
end 'send'

function main() returns ExitCode
	let s = spawn Sink.create()
	try send(s, r: Resp.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3991: specs/linear-types/a-send-with-a-throwing-operand-while-a-linear-value-is-live-is-refused.maxon:45:8: 'thrv(1)' fails with 'Oops' and 's.take(r, extra: try thrv(1))' fails with 'Sink.take.sendError', but a 'try' handles one error type: give 'thrv(1)' a 'try' of its own, with its own 'otherwise'
```

<!-- test: otherwise-ignore-on-a-failed-send-drops-the-linear-argument -->
A failed send hands the argument back inside the error, so `otherwise ignore` drops a `Resp`.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = 1
		r.fin()
	end 'take'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	try s.take(r) otherwise ignore
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:36:2: this try drops the error it catches without naming it, but 'Sink.take.sendError' cannot be dropped ('Sink.take.sendError' holds 'Resp' in the payload 'r' of its case 'serviceStopped'; 'Resp' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: a-match-arm-that-leaves-the-linear-payload-unconsumed-is-refused -->
An arm of a `match consumes` that binds the payload `r` and only reads it leaves it unended.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then print("{r.peek()}\n")
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	settle(Maybe.nothing)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:27:3: 'r' still holds its value when its scope ends, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-match-arm-that-binds-no-name-for-a-linear-payload-is-refused -->
An arm of a `match consumes` that names no binding for the payload leaves it unended.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some then print("some\n")
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	settle(Maybe.nothing)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:27:3: this arm drops the payload 'r' that it does not name, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-default-arm-cannot-cover-a-case-with-a-linear-payload -->
A `default` arm of a `match consumes` covers the case with a payload that cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		nothing then print("nothing\n")
		default panic("other")
	end 'which'
end 'settle'

function main() returns ExitCode
	settle(Maybe.nothing)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:28:3: this arm drops the payload 'r' that it does not name, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: an-isolated-linear-variable-handed-to-a-consuming-callee-is-moved-not-lent -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function use(consumes r Resp)
	r.fin()
end 'use'

function main() returns ExitCode
	let r = Resp.create(1) as Resp
	use(r)
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/an-isolated-linear-variable-handed-to-a-consuming-callee-is-moved-not-lent.maxon:27:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: a-reply-handed-to-a-function-that-answers-it-is-moved-not-lent -->

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias CodeReply = Reply with Code

function ansNow(consumes waiting CodeReply)
	waiting.answer(3)
end 'ansNow'

service Dr has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ask() returns Code throws ReplyStopped
		let pending = reply.later()
		ansNow(pending)
		pending.answer(4)
		return
	end 'ask'
end 'Dr'

function main() returns ExitCode
	let d = spawn Dr.create()
	let asked = try d.ask() otherwise panic("sent")
	let answer = try await asked otherwise panic("answered")
	print("{answer}\n")
	d.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-reply-handed-to-a-function-that-answers-it-is-moved-not-lent.maxon:36:3: use of moved value 'pending': its ownership moved to parameter 'waiting'
```

<!-- test: a-finalizer-that-throws-after-destruct-is-caught-without-the-value-live -->
A finalizer may throw once it has ended the value: the receiver moved into the call, so the handler of the `try` holds nothing live.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Oops implements Error
	bad
end 'Oops'

type Gate
	var n as Code

	static function create(n Code) returns Self
		return Self{n: n}
	end 'create'

	function close(destructs self) throws Oops
		let code = self.n
		if code == 0 'zero'
			throw Oops.bad
		end 'zero'
	end 'close'
end 'Gate'

function main() returns ExitCode
	Resp.create(1).fin()
	try Gate.create(0).close() otherwise ignore
	let g = Gate.create(1)
	try g.close() otherwise ignore
	let h = Gate.create(0)
	try h.close() otherwise (e) 'failed'
		print("closed with {e.name}\n")
	end 'failed'
	return 0
end 'main'
```
```stdout
fin 1
closed with bad
```
```exitcode
0
```

<!-- test: a-generic-type-with-a-finalizer-is-linear -->
`Cell with Number` is linear because `Cell` declares a finalizer, and `drop` consumes it.
```maxon
typealias Number = int(0 to 999)

type Cell uses Item
	var item as Item

	static function holding(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'holding'
	function release(destructs self) where Item implements Droppable
	end 'release'
end 'Cell'

typealias NumberCell = Cell with Number

function drop(consumes cell NumberCell)
	cell.release()
end 'drop'

function main() returns ExitCode
	let cell = NumberCell.holding(5)
	drop(cell)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-linear-instance-of-a-generic-type-dropped-is-refused -->
`Cell with Number` is linear because `Cell` declares a destructor, and `main` leaves `cell` unended.

```maxon
typealias Number = int(0 to 999)

type Cell uses Item
	var item as Item

	static function holding(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'holding'

	function peek() returns Item where Item implements Copyable
		return self.item.clone()
	end 'peek'

	function release(destructs self) where Item implements Droppable
	end 'release'
end 'Cell'

typealias NumberCell = Cell with Number

function main() returns ExitCode
	let cell = NumberCell.holding(5)
	print("held {cell.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:24:2: 'cell' still holds its value at this 'return', which drops it, but 'Cell with Number' cannot be dropped ('Cell with Number' has a destructor); a 'Cell with Number' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: an-array-literal-of-linear-values-cannot-be-dropped -->
An array literal of two `Resp` values is an array that cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let xs = [Resp.create(1), Resp.create(2)]
	print("{xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/linear-types/an-array-literal-of-linear-values-cannot-be-dropped.maxon:23:2: 'xs' still holds its value at this 'return', which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: a-map-of-linear-values-is-refused -->
A `Map` holds values it may drop, so a value type with a destructor is not accepted.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let m = ["a": Resp.create(1)]
	print("{m.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: <fragment>:21:11: the type argument 'Resp' for 'Value' must be Droppable, but 'Resp' has a destructor: a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-generic-record-holding-a-linear-value-cannot-be-dropped -->
A generic record built around a `Resp` holds a value that cannot be dropped, so `c` cannot be dropped.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type Cell uses Item
	var item as Item

	static function holding(consumes item Item) returns Self
		return Self{item: item}
	end 'holding'

	function count() returns Code
		return 1
	end 'count'
end 'Cell'

function main() returns ExitCode
	let c = Cell.holding(Resp.create(1))
	print("{c.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:2: 'c' still holds its value at this 'return', which drops it, but 'Cell with Resp' cannot be dropped ('Cell with Resp' holds 'Resp' in its field 'item'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-closure-that-builds-a-linear-value-cannot-fill-a-mapped-array -->
`map` answers an array of its own element type, so a closure returning a linear value for an integer array is a type mismatch and no `Array with Resp` is ever built.
```maxon
typealias Code = int(0 to 999)

typealias CodeArray = Array with Code

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let codes = CodeArray from [1, 2, 3]
	let made = codes.map(function(n) gives Resp.create(n))
	print("{made.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/linear-types/a-closure-that-builds-a-linear-value-cannot-fill-a-mapped-array.maxon:24:41: Cannot return 'Resp' from function declared to return 'Code'
```

<!-- test: a-linear-value-passes-through-a-generic-function-that-consumes-it -->
A generic function that takes its argument `consumes` and returns it hands the `Resp` back, and the caller ends it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function keep(consumes x T) uses T returns T
	return x
end 'keep'

function main() returns ExitCode
	let r = Resp.create(1)
	let s = keep(r)
	s.fin()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fin 1
```

<!-- test: a-module-let-of-a-linear-type-is-refused -->
A module constant is read any number of times, so a type that cannot be copied is not a constant.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

let shared = Resp.create(7)

function main() returns ExitCode
	shared.fin()
	shared.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:20:5: constant 'shared' has type 'Resp', which is not Copyable, and a constant is read any number of times: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-static-let-of-a-linear-type-is-refused -->
A `static let` is a constant read any number of times, so a type that cannot be copied is not one.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code
	static let shared = Self{code: 7}

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'

	static function useShared()
		Resp.shared.fin()
	end 'useShared'
end 'Resp'

function main() returns ExitCode
	Resp.useShared()
	Resp.useShared()
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:6:13: constant 'Resp.shared' has type 'Resp', which is not Copyable, and a constant is read any number of times: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-linear-value-cannot-be-passed-to-an-interface-typed-parameter -->
An interface value drops what it holds, so a `Resp` is not accepted where an interface type is wanted.

```maxon
typealias Code = int(0 to 999)

interface Describable
	function peek() returns Code
end 'Describable'

type Resp implements Describable
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function show(d Describable) returns Code
	return d.peek()
end 'show'

function main() returns ExitCode
	let r = Resp.create(1)
	print("{show(r)}\n")
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:30:10: a value of 'Resp' cannot be put in a 'Describable' value, which drops what it holds: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-linear-value-cannot-be-returned-as-an-interface-value -->
An interface value drops what it holds, so a `Resp` is not returned as one.

```maxon
typealias Code = int(0 to 999)

interface Describable
	function peek() returns Code
end 'Describable'

type Resp implements Describable
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function widen(consumes r Resp) returns Describable
	return r
end 'widen'

function main() returns ExitCode
	let d = widen(Resp.create(1))
	print("{d.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:25:2: a value of 'Resp' cannot be put in a 'Describable' value, which drops what it holds: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-linear-value-cannot-be-cast-to-an-interface -->
An `as` cast to an interface type puts the `Resp` in an interface value, which would drop it.

```maxon
typealias Code = int(0 to 999)

interface Describable
	function peek() returns Code
end 'Describable'

type Resp implements Describable
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function widen(consumes r Resp) returns Describable
	return r as Describable
end 'widen'

function main() returns ExitCode
	let d = widen(Resp.create(1))
	print("{d.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:25:11: a value of 'Resp' cannot be put in a 'Describable' value, which drops what it holds: 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: a-call-through-an-interface-may-wait-with-a-linear-value-live -->
A call through an interface requirement may wait, since a wait returns to the frame that waits, so `viaInterface` holds a `Resp` across it and ends it afterwards.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Doubler has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function twice(x Code) returns Code
		return x
	end 'twice'
end 'Doubler'

interface Asker
	function ask(x Code) returns Code
end 'Asker'

type Waiting implements Asker
	var d as Doubler.handle

	static function create(consumes d Doubler.handle) returns Self
		return Self{d: d}
	end 'create'

	function ask(x Code) returns Code
		return try await self.d.twice(x) otherwise 0
	end 'ask'
end 'Waiting'

function viaInterface(a Asker, consumes r Resp) returns Code
	let n = a.ask(1)
	r.fin()
	return n
end 'viaInterface'

function main() returns ExitCode
	let d = spawn Doubler.create()
	print("{viaInterface(Waiting.create(d.handle), r: Resp.create(1))}\n")
	d.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fin 1
1
```

<!-- test: a-spawn-of-a-factory-that-throws-takes-a-linear-argument -->
A factory that throws after taking `r` ends it on every path, so the `spawn` takes a `Resp` whichever way the factory ends.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum SinkError implements Error
	refused
end 'SinkError'

service Sink has stopPolicy Drain
	var n as Code

	static function create(consumes r Resp) returns Self throws SinkError
		if r.peek() > 500 'tooHigh'
			r.fin()
			throw SinkError.refused
		end 'tooHigh'
		r.fin()
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Sink'

function main() returns ExitCode
	let s = try spawn Sink.create(Resp.create(1)) otherwise return 1
	try s.bump() otherwise ignore
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fin 1
```

<!-- test: cond-over-two-linear-locals-is-refused -->
A conditional expression moves each local it names on one path only, so the other path would drop it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function pick(flag bool) returns Code
	let a = Resp.create(1)
	let b = Resp.create(2)
	let c = a if flag else b
	let n = c.peek()
	c.fin()
	return n
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:23:10: 'a' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3919: <fragment>:23:25: 'b' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: a-conditional-expression-whose-arms-build-the-value-is-accepted -->
Each arm builds a fresh `Resp`, so the join holds exactly one value and `c` consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function pick(flag bool) returns Code
	let c = Resp.create(1) if flag else Resp.create(2)
	let n = c.peek()
	c.fin()
	return n
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	print("{pick(false)}\n")
	return 0
end 'main'
```
```stdout
fin 1
1
fin 2
2
```
```exitcode
0
```

<!-- test: a-merge-naming-one-linear-local-in-every-arm-moves-it-once -->
A conditional or a `match` expression whose every arm names the same linear local moves it once, nested merges included, and the merged value carries its obligation: consuming the merged value consumes the local.
```maxon
typealias Code = int(0 to 999)

enum Pick
	first
	second
	third
end 'Pick'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function viaCond(flag bool)
	let a = Resp.create(1)
	let c = a if flag else a
	c.fin()
end 'viaCond'

function viaNestedCond(flag bool, inner bool)
	let a = Resp.create(2)
	let c = (a if inner else a) if flag else a
	c.fin()
end 'viaNestedCond'

function viaMatch(p Pick)
	let a = Resp.create(3)
	let c = match p 'k'
		first gives a
		second gives a
		third gives a
	end 'k'
	c.fin()
end 'viaMatch'

function viaNestedMatch(p Pick, inner bool)
	let a = Resp.create(4)
	let c = match p 'k'
		first gives a
		second gives a if inner else a
		third gives a
	end 'k'
	c.fin()
end 'viaNestedMatch'

function main() returns ExitCode
	viaCond(true)
	viaCond(false)
	viaNestedCond(false, inner: true)
	viaNestedCond(true, inner: false)
	viaMatch(Pick.first)
	viaMatch(Pick.third)
	viaNestedMatch(Pick.second, inner: true)
	viaNestedMatch(Pick.second, inner: false)
	return 0
end 'main'
```
```stdout
fin 1
fin 1
fin 2
fin 2
fin 3
fin 3
fin 4
fin 4
```
```exitcode
0
```

<!-- test: a-linear-local-a-cond-moved-is-refused-after-it -->
The conditional moved `a`, nested or not, so finalizing it again is a use after the move.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function viaCond(flag bool)
	let a = Resp.create(1)
	let c = a if flag else a
	c.fin()
	a.fin()
end 'viaCond'

function viaNestedCond(flag bool, inner bool)
	let a = Resp.create(2)
	let c = (a if inner else a) if flag else a
	c.fin()
	a.fin()
end 'viaNestedCond'

function main() returns ExitCode
	viaCond(true)
	viaNestedCond(true, inner: true)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-linear-local-a-cond-moved-is-refused-after-it.maxon:20:2: use of moved value 'a': its ownership moved to the result of a conditional or match
error E3102: specs/linear-types/a-linear-local-a-cond-moved-is-refused-after-it.maxon:27:2: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: a-linear-local-a-match-expression-moved-is-refused-after-it -->
The `match` expression moved `a`, nested or not, so finalizing it again is a use after the move.
```maxon
typealias Code = int(0 to 999)

enum Pick
	first
	second
end 'Pick'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function viaMatch(p Pick)
	let a = Resp.create(1)
	let c = match p 'k'
		first gives a
		second gives a
	end 'k'
	c.fin()
	a.fin()
end 'viaMatch'

function viaNestedMatch(p Pick, inner bool)
	let a = Resp.create(2)
	let c = match p 'k'
		first gives a
		second gives a if inner else a
	end 'k'
	c.fin()
	a.fin()
end 'viaNestedMatch'

function main() returns ExitCode
	viaMatch(Pick.first)
	viaNestedMatch(Pick.second, inner: true)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-linear-local-a-match-expression-moved-is-refused-after-it.maxon:28:2: use of moved value 'a': its ownership moved to the result of a conditional or match
error E3102: specs/linear-types/a-linear-local-a-match-expression-moved-is-refused-after-it.maxon:38:2: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-one-linear-local-lent-to-a-method-call-is-refused -->
A conditional of one local moves the local into a temporary, and a method call that only lends the temporary leaves it to be dropped when the statement ends.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'

	function peek() returns Code
		return self.code
	end 'peek'
end 'Resp'

function pick(flag bool) returns Code
	let a = Resp.create(1)
	let n = (a if flag else a).peek()
	return n
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:22:13: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-cond-naming-a-linear-local-in-one-arm-is-refused -->
A conditional that names `a` in one arm only moves it on that path.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function pick(flag bool)
	let a = Resp.create(1)
	let c = a if flag else Resp.create(2)
	c.fin()
end 'pick'

function main() returns ExitCode
	pick(true)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:18:10: 'a' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: a-branch-consuming-a-linear-local-in-one-arm-is-refused -->
A branch that ends `a` in one arm only moves it on that path.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function pick(flag bool)
	let a = Resp.create(1)
	if flag 'chosen'
		a.fin()
	end 'chosen' else 'built'
		Resp.create(2).fin()
	end 'built'
end 'pick'

function main() returns ExitCode
	pick(true)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:19:3: 'a' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: a-try-fallback-naming-a-linear-local-is-refused -->
A `try` fallback that names `a` moves it on the failing path only.

```maxon
typealias Code = int(0 to 999)

enum MkError implements Error
	none
end 'MkError'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Code) returns Resp throws MkError
	if code == 0 'absent'
		throw MkError.none
	end 'absent'
	return Resp.create(code)
end 'make'

function viaTry(code Code)
	let a = Resp.create(1)
	let c = try make(code) otherwise a
	c.fin()
end 'viaTry'

function viaNestedTry(code Code, flag bool)
	let a = Resp.create(2)
	let c = (try make(code) otherwise a) if flag else a
	c.fin()
end 'viaNestedTry'

function main() returns ExitCode
	viaTry(0)
	viaNestedTry(0, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:29:35: 'a' is moved into the result of a 'try' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3919: <fragment>:35:36: 'a' is moved into the result of a 'try' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: a-linear-local-a-try-fallback-moved-is-refused-after-it -->
A `try` fallback that names `a` moves it on the failing path only, and a later read of `a` is a read of a moved value.

```maxon
typealias Code = int(0 to 999)

enum MkError implements Error
	none
end 'MkError'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Code) returns Resp throws MkError
	if code == 0 'absent'
		throw MkError.none
	end 'absent'
	return Resp.create(code)
end 'make'

function viaTry(code Code)
	let a = Resp.create(1)
	let c = try make(code) otherwise a
	c.fin()
	a.fin()
end 'viaTry'

function main() returns ExitCode
	viaTry(0)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:29:35: 'a' is moved into the result of a 'try' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: <fragment>:31:2: use of moved value 'a': its ownership moved to the result of a 'try'
```

<!-- test: a-break-out-of-a-loop-with-a-live-linear-value-is-refused -->
A `break` leaves the lap with `r` still held, which drops it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	for i in 0 upto 3 'loop'
		let r = Resp.create(i)
		if i == 1 'brk'
			break
		end 'brk'
		r.fin()
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:24:4: 'r' still holds its value at this 'break', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-continue-past-a-live-linear-value-is-refused -->
A `continue` leaves the lap with `r` still held, which drops it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	for i in 0 upto 3 'loop'
		let r = Resp.create(i)
		if i == 1 'skip'
			continue
		end 'skip'
		r.fin()
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:24:4: 'r' still holds its value at this 'continue', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-default-arm-over-a-linear-union-covers-cases-with-no-linear-payload -->
`count` and `nothing` carry no linear value, so the `default` arm may take them, and the match ends the scrutinee on that path as the `data` arm does.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Msg
	data(r Resp)
	count(n Code)
	nothing
end 'Msg'

function handle(consumes m Msg)
	match consumes m 'k'
		data(r) then r.fin()
		default panic("not data")
	end 'k'
end 'handle'

function main() returns ExitCode
	handle(Msg.data(Resp.create(1)))
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-default-that-throws-over-a-linear-union-does-not-drop-the-scrutinee -->
The throwing `default` leaves the function with `m` holding only a non-linear payload, so no linear value is dropped on that path.
```maxon
typealias Code = int(0 to 999)

enum HandleError implements Error
	notData
end 'HandleError'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Msg
	data(r Resp)
	count(n Code)
	nothing
end 'Msg'

function handle(consumes m Msg) throws HandleError
	match consumes m 'k'
		data(r) then r.fin()
		default throws HandleError.notData
	end 'k'
end 'handle'

function main() returns ExitCode
	try handle(Msg.data(Resp.create(1))) otherwise ignore
	try handle(Msg.count(5)) otherwise ignore
	try handle(Msg.nothing) otherwise ignore
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-consumes-self-method-that-never-consumes-its-receiver-names-self -->
A `consumes self` method that only reads `self` leaves it unended where the method returns.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'

	function wasteful(consumes self)
		print("wasteful {self.code}\n")
	end 'wasteful'
end 'Resp'

function main() returns ExitCode
	Resp.create(1).wasteful()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:19:11: 'self' still holds its value when its scope ends, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-linear-message-queued-when-the-service-shuts-down-is-consumed-by-the-service -->
<!-- procs: 1 -->
One processor and no yield in `main` keep the service from running while two sends queue behind its start. `requestStop()` closes the mailbox of a `Drain` service, so both queued messages still reach `take`, which consumes each, and a send after the request hands its value back in `serviceStopped`. The refused send is consumed first because the service has not run yet.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = try self.n + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function sendOne(s Sink.handle, code Code)
	let r = Resp.create(code)
	try s.take(r) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'why'
	end 'refused'
end 'sendOne'

function main() returns ExitCode
	let s = spawn Sink.create()
	sendOne(s, code: 1)
	sendOne(s, code: 2)
	s.handle.requestStop()
	sendOne(s, code: 3)
	s.stop()
	return 0
end 'main'
```
```stdout
fin 3
fin 1
fin 2
```
```exitcode
0
```

<!-- test: dropped-promises-and-linear-values-are-reported-in-the-order-of-the-drops -->
The dropped promise `p` and the overwritten `Resp` are reported in the order the drops happen.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function work() returns Code
	sleep(1)
	return 1
end 'work'

function main() returns ExitCode
	var r = Resp.create(1)
	r = Resp.create(2)
	var p = async work()
	p = async work()
	print("{p.isComplete()} {r.peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:27:2: this assignment drops the value that 'r' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3213: <fragment>:29:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
error E3213: <fragment>:31:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
error E3919: <fragment>:31:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: assigning-over-a-variable-that-holds-the-case-without-a-linear-payload-is-refused -->
A variable of a union type that carries a `Resp` is dropped by its type when it is assigned, whichever case it holds, so the assignment is refused even where the old case holds no `Resp`.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.nothing
	m = Maybe.some(Resp.create(1))
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:30:2: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-branch-that-assigns-over-a-union-variable-is-refused -->
An assignment in one branch drops what the variable holds there, whichever case that is.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function ready() returns bool
	return true
end 'ready'

function main() returns ExitCode
	var m = Maybe.nothing
	if ready() 'fill'
		m = Maybe.some(Resp.create(1))
	end 'fill'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:3: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-loop-that-assigns-over-a-union-variable-is-refused -->
An assignment at the start of a lap drops what the variable holds there; the assignment after `settle` moved the union is accepted.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.nothing
	for _ in 0 upto 2 'lap'
		m = Maybe.some(Resp.create(1))
		settle(m)
		m = Maybe.nothing
	end 'lap'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:31:3: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-try-body-that-assigns-over-a-union-variable-is-refused -->
An assignment in the body of a `try` drops what the variable holds, whichever case that is.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

enum Oops implements Error
	bad
end 'Oops'

function fail() returns Code throws Oops
	throw Oops.bad
end 'fail'

function main() returns ExitCode
	var m = Maybe.nothing
	try 'body'
		m = Maybe.some(Resp.create(1))
		let code = fail()
		print("{code}\n")
	end 'body' otherwise (e) 'h'
		match e 'k'
			bad then settle(m)
		end 'k'
		m = Maybe.nothing
	end 'h'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:39:3: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: overwriting-a-variable-that-holds-the-linear-case-is-refused -->
Assigning over a variable that holds the case with a `Resp` drops that `Resp`.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	m = Maybe.nothing
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:30:2: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: overwriting-a-variable-that-holds-the-linear-case-on-one-path-is-refused -->
Assigning over a variable that holds the case with a `Resp` on one path drops that `Resp` there.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function ready() returns bool
	return true
end 'ready'

function main() returns ExitCode
	var m = Maybe.nothing
	if ready() 'fill'
		m = Maybe.some(Resp.create(1))
	end 'fill'
	m = Maybe.nothing
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:3: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: <fragment>:37:2: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: overwriting-a-variable-bound-to-a-call-result-is-refused -->
Assigning over a variable bound to the result of a call drops the union the call returned.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = recycle(Resp.create(3))
	m = Maybe.nothing
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:2: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: an-arm-reassigns-the-linear-union-it-matched-after-consuming-the-payload -->
The match consumes `m`, so the arms may give it a new value: `recycle` consumes the payload and answers a fresh `Maybe`, and the `nothing` arm refills it with another.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	match consumes m 'which'
		some(r) then m = recycle(r)
		nothing then m = Maybe.some(Resp.create(4))
	end 'which'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
fin 9
```
```exitcode
0
```

<!-- test: an-arm-rebuilds-the-linear-union-from-its-own-payload -->
The payload the arm binds is owned, so the arm may wrap it into the union it matched.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function rewrap(consumes r Resp) returns Maybe
	return Maybe.some(r)
end 'rewrap'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	match consumes m 'which'
		some(r) then m = rewrap(r)
		nothing then m = Maybe.nothing
	end 'which'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: a-union-refilled-in-only-one-arm-is-consumed-on-the-other -->
The arm of a `match` on `m` moves `r` into `recycle` and assigns the result to `m`, which `m` holds no more; the other arm leaves `m` held and the later `settle` reads a value that may be moved.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	match consumes m 'which'
		some(r) then m = recycle(r)
		nothing then print("nothing\n")
	end 'which'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:17: 'm' is moved into a 'match consumes' here on one path only, so the other path would drop it, but 'Maybe' cannot be dropped; move it on every path, or end it on every path
error E3102: <fragment>:39:9: use of moved value 'm': its ownership moved to a 'match consumes'
```

<!-- test: an-arm-that-refills-the-union-without-consuming-its-payload-is-refused -->
An arm that assigns the union a new `Resp` without ending the one it matched leaves `r` unended.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	match consumes m 'which'
		some(r) then m = Maybe.some(Resp.create(5))
		nothing then m = Maybe.nothing
	end 'which'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:31:3: 'r' still holds its value when its scope ends, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-loop-refills-the-union-it-matched-in-every-arm -->
Every arm gives `m` a new value before the lap ends, so the next lap matches a live union.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for _ in 0 upto 2 'lap'
		match consumes m 'm'
			some(r) then m = recycle(r)
			nothing then m = Maybe.nothing
		end 'm'
	end 'lap'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
fin 9
fin 9
```
```exitcode
0
```

<!-- test: a-loop-refills-the-union-it-matched-in-only-one-arm -->
A loop whose body moves `m` in one arm and refills it there reads `m` on the next lap as a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for _ in 0 upto 2 'lap'
		match consumes m 'm'
			some(r) then m = recycle(r)
			nothing then print("nothing\n")
		end 'm'
	end 'lap'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:18: use of moved value 'm': it was moved in an earlier iteration of this loop
```

<!-- test: a-loop-continues-before-refilling-the-union-it-matched -->
A `continue` before the refill leaves the next lap reading a moved union.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for i in 0 upto 3 'lap'
		match consumes m 'm'
			some(r) then r.fin()
			nothing then print("nothing\n")
		end 'm'
		if i == 0 'first'
			continue
		end 'first'
		m = Maybe.some(Resp.create(2))
	end 'lap'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:18: use of moved value 'm': it was moved in an earlier iteration of this loop
```

<!-- test: a-loop-continues-after-refilling-the-union-it-matched -->
The refill comes before the `continue`, so both ways out of the lap leave `m` live.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for i in 0 upto 3 'lap'
		match consumes m 'm'
			some(r) then m = recycle(r)
			nothing then m = Maybe.nothing
		end 'm'
		if i == 0 'first'
			continue
		end 'first'
		print("lap {i}\n")
	end 'lap'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
fin 9
lap 1
fin 9
lap 2
fin 9
```
```exitcode
0
```

<!-- test: a-while-loop-refills-the-union-it-matched-in-every-arm -->
The same refill under a `while`.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	var laps = 0 as Code
	while laps < 2 'again'
		match consumes m 'm'
			some(r) then m = recycle(r)
			nothing then m = Maybe.nothing
		end 'm'
		laps = laps + 1
	end 'again'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
fin 9
fin 9
```
```exitcode
0
```

<!-- test: a-while-loop-refills-the-union-it-matched-in-only-one-arm -->
A `while` loop whose body moves `m` in one arm and refills it there reads `m` on the next lap as a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	var laps = 0 as Code
	while laps < 2 'again'
		match consumes m 'm'
			some(r) then m = recycle(r)
			nothing then print("nothing\n")
		end 'm'
		laps = laps + 1
	end 'again'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:18: use of moved value 'm': it was moved in an earlier iteration of this loop
```

<!-- test: a-nested-loop-refills-the-union-it-matched-in-every-arm -->
The match sits in the inner loop and the union lives across both.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for _ in 0 upto 2 'outer'
		for _ in 0 upto 2 'inner'
			match consumes m 'm'
				some(r) then m = recycle(r)
				nothing then m = Maybe.nothing
			end 'm'
		end 'inner'
	end 'outer'
	settle(m)
	return 0
end 'main'
```
```stdout
fin 1
fin 9
fin 9
fin 9
fin 9
```
```exitcode
0
```

<!-- test: a-nested-loop-refills-the-union-it-matched-in-only-one-arm -->
A nested loop whose inner body moves `m` in one arm and refills it there reads `m` on the next lap as a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin()
		nothing then print("nothing\n")
	end 'which'
end 'settle'

function recycle(consumes r Resp) returns Maybe
	r.fin()
	return Maybe.some(Resp.create(9))
end 'recycle'

function main() returns ExitCode
	var m = Maybe.some(Resp.create(1))
	for _ in 0 upto 2 'outer'
		for _ in 0 upto 2 'inner'
			match consumes m 'm'
				some(r) then m = recycle(r)
				nothing then print("nothing\n")
			end 'm'
		end 'inner'
	end 'outer'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:19: use of moved value 'm': it was moved in an earlier iteration of this loop
```

<!-- test: a-linear-value-rebound-as-isolated-is-consumed-through-the-new-name -->
`as isolated` on a bare local hands the linear value to the new name, whose finalizer consumes it.
```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let a = r as Resp
	a.fin()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-source-of-an-isolated-rebind-of-a-linear-value-is-refused -->
The rebind moved the value, so its source cannot be finalized too.
```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let a = r as Resp
	r.fin()
	a.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/the-source-of-an-isolated-rebind-of-a-linear-value-is-refused.maxon:17:2: use of moved value 'r': its ownership moved to a cast
```

<!-- test: a-union-holding-a-linear-value-rebound-as-isolated-is-consumed-by-its-match -->
The rebound union is consumed by the `match` over it, in the arm that binds the linear payload.
```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

union Wrapped
	empty
	filled(resp Resp)
end 'Wrapped'

function main() returns ExitCode
	let r = Wrapped.filled(Resp.create(0)) as Wrapped
	let a = r as Wrapped
	match consumes a 'which'
		empty then print("empty\n")
		filled(held) then held.fin()
	end 'which'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-linear-parameter-discarded-with-let-underscore-is-refused -->
A function that takes `r` `consumes` and neither ends nor moves it leaves it unended where it returns.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function drop(consumes r Resp)
end 'drop'

function main() returns ExitCode
	let r = Resp.create(0)
	drop(r)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:14:15: 'r' still holds its value when its scope ends, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: destruct-self-in-a-loop-is-refused-on-the-next-lap -->
`f` calls a destructor of `self` inside a `while` loop, so the second lap reads a moved `self`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function end2(destructs self)
	end 'end2'

	function f(destructs self)
		var i = 2 as Num
		while i != 0 'w1'
			self.end2()
			i = 0
		end 'w1'
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:4: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: destruct-self-in-a-for-loop-is-refused-on-the-next-lap -->
`f` calls a destructor of `self` inside a `for` loop, so the second lap reads a moved `self`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function end2(destructs self)
	end 'end2'

	function f(destructs self)
		for i in 0 upto 2 'laps'
			self.end2()
		end 'laps'
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:4: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: destruct-self-in-a-nested-loop-is-refused-on-the-next-lap -->
`f` calls a destructor of `self` inside the inner of two loops, so a later lap reads a moved `self`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function end2(destructs self)
	end 'end2'

	function f(destructs self)
		var i = 2 as Num
		while i != 0 'outer'
			var j = 2 as Num
			while j != 0 'inner'
				self.end2()
				j = 0
			end 'inner'
			i = 0
		end 'outer'
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:5: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: destruct-self-before-a-return-in-a-loop-runs -->
A `destruct self` that leaves the function repeats nothing, and the path past the loop destructs the value too.
```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self)
		var i = 2 as Num
		while i != 0 'w1'
			if i == 1 'last'
				return
			end 'last'
			i = try i - 1 otherwise panic("out of range")
		end 'w1'
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-consuming-receiver-handed-on-in-a-loop-is-refused-on-the-next-lap -->
Every way of moving the receiver out reads it first, so a loop that moves it is judged by its next lap.
```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function f(consumes self)
		var i = 2 as Num
		while i != 0 'w1'
			sink(self)
			i = try i - 1 otherwise panic("out of range")
		end 'w1'
	end 'f'
end 'Fz'

function sink(consumes z Fz)
	z.fin()
end 'sink'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-consuming-receiver-handed-on-in-a-loop-is-refused-on-the-next-lap.maxon:16:9: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: a-linear-value-rebound-as-isolated-in-a-branch-and-a-loop-is-consumed -->
The rebind is judged where it is written: on one arm of an `if`, and once per lap of a loop.
```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function pick(flag bool)
	let r = Resp.create(0) as Resp
	if flag 'whether'
		let a = r as Resp
		a.fin()
	end 'whether' else 'otherwise'
		r.fin()
	end 'otherwise'
end 'pick'

function laps()
	var i = 0 as Num
	while i != 2 'each'
		let r = Resp.create(i) as Resp
		let a = r as Resp
		a.fin()
		i = try i + 1 otherwise panic("out of range")
	end 'each'
end 'laps'

function main() returns ExitCode
	pick(true)
	pick(false)
	laps()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-finalizer-reads-nothing-of-its-receiver-after-destruct -->
A destructor that reads `self` after calling another destructor on it reads a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function end2(destructs self)
	end 'end2'

	function fin(destructs self) returns Code
		self.end2()
		return self.code
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	_ = r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:10: use of moved value 'self': its ownership moved to a destructor
```

<!-- test: a-finalizer-writes-nothing-of-its-receiver-after-destruct -->
A destructor that writes a field of `self` after calling another destructor on it writes a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function end2(destructs self)
	end 'end2'

	function fin(destructs self)
		self.end2()
		self.code = 3
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:3: use of moved value 'self': its ownership moved to a destructor
```

<!-- test: a-method-that-does-not-take-consumes-self-cannot-return-it -->
A method that does not take `consumes self` only lends `self`, so it does not return it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function me() returns Resp
		return self
	end 'me'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	let again = r.me()
	again.fin()
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:12:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: a-method-that-does-not-take-consumes-self-cannot-build-a-union-around-it -->
A method that does not take `consumes self` only lends `self`, so it does not build a union around it.

```maxon
typealias Code = int(0 to 999)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function wrap() returns Sent
		return Sent.notSent(self)
	end 'wrap'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	let s = r.wrap()
	match consumes s 'x'
		ok then break
		notSent(held) then held.fin()
	end 'x'
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:23: 'self' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: a-union-carrying-a-linear-value-cannot-be-cloned -->
A union that carries a `Resp` has no copy.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

union Held
	none
	held(r Resp)
end 'Held'

function settle(consumes h Held)
	match consumes h 'x'
		none then break
		held(r) then r.fin()
	end 'x'
end 'settle'

function main() returns ExitCode
	let u = Held.held(Resp.create(1))
	let c = u.clone()
	settle(u)
	settle(c)
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:28:12: a value of 'Held' cannot be copied: 'Held' holds 'Resp' in the payload 'r' of its case 'held'; 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or move the value instead of copying it
```

<!-- test: a-variable-refilled-in-only-one-branch-is-moved-after-the-branch -->
`r` was moved by `fin`, and the branch that refills it may not run, so the last `fin` reads a value that may be moved.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Resp'

function again() returns bool
	return false
end 'again'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin()
	if again() 'refill'
		r = Resp.create(1)
	end 'refill'
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:20:2: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: <fragment>:24:2: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: a-variable-refilled-in-every-branch-is-live-after-the-branches -->
The `else` refills too, so `r` is live on both paths and the last `fin` consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function again() returns bool
	return false
end 'again'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin()
	if again() 'refill'
		r = Resp.create(1)
	end 'refill' else 'refillOther'
		r = Resp.create(2)
	end 'refillOther'
	r.fin()
	return 0
end 'main'
```
```stdout
fin 0
fin 2
```
```exitcode
0
```

<!-- test: a-match-in-the-then-branch-leaves-the-union-to-the-else-branch -->
The `then` branch consumes `m` by matching it, and the `else` branch is a different path that still owns it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		nothing then break
		some(r) then r.fin()
	end 'which'
end 'settle'

function ready(n Code) returns bool
	return n > 0
end 'ready'

function main() returns ExitCode
	let m = Maybe.some(Resp.create(1))
	if ready(0) 'pick'
		match consumes m 'direct'
			nothing then break
			some(r) then r.fin()
		end 'direct'
	end 'pick' else 'other'
		settle(m)
	end 'other'
	return 0
end 'main'
```
```stdout
fin 1
```
```exitcode
0
```

<!-- test: each-branch-of-an-if-may-match-the-same-linear-union -->
Neither branch sees the other's consumption of `m`.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

function ready(n Code) returns bool
	return n > 0
end 'ready'

function main() returns ExitCode
	let m = Maybe.some(Resp.create(2))
	if ready(1) 'pick'
		match consumes m 'first'
			nothing then break
			some(r) then r.fin()
		end 'first'
	end 'pick' else 'other'
		match consumes m 'second'
			nothing then break
			some(r) then r.fin()
		end 'second'
	end 'other'
	return 0
end 'main'
```
```stdout
fin 2
```
```exitcode
0
```

<!-- test: a-union-consumed-on-one-path-is-consumed-after-the-join -->
A `match` that consumes `m` on one path leaves it moved after the join.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		nothing then break
		some(r) then r.fin()
	end 'which'
end 'settle'

function ready(n Code) returns bool
	return n > 0
end 'ready'

function main() returns ExitCode
	let m = Maybe.some(Resp.create(3))
	if ready(1) 'pick'
		match consumes m 'direct'
			nothing then break
			some(r) then r.fin()
		end 'direct'
	end 'pick'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:35:18: 'm' is moved into a 'match consumes' here on one path only, so the other path would drop it, but 'Maybe' cannot be dropped; move it on every path, or end it on every path
error E3102: <fragment>:40:9: use of moved value 'm': its ownership moved to a 'match consumes'
```

<!-- test: a-union-with-a-managed-payload-is-matched-in-each-branch-of-an-if -->
The same holds for a union that is not linear: a branch that consumed the payload does not stop the other branch matching it.
```maxon
typealias Code = int(0 to 999)

union Name
	none
	some(text String)
end 'Name'

function ready(n Code) returns bool
	return n > 0
end 'ready'

function main() returns ExitCode
	let n = Name.some("left")
	if ready(1) 'pick'
		match n 'first'
			none then break
			some(text) then print("first {text}\n")
		end 'first'
	end 'pick' else 'other'
		match n 'second'
			none then break
			some(text) then print("second {text}\n")
		end 'second'
	end 'other'
	return 0
end 'main'
```
```stdout
first left
```
```exitcode
0
```

<!-- test: a-linear-union-held-in-an-isolated-local-is-matched-where-it-stands -->
`m` is an `isolated` local that holds a linear union, and the `match` consumes it.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

function ready(n Code) returns bool
	return n > 0
end 'ready'

function main() returns ExitCode
	let m = Maybe.some(Resp.create(4)) as Maybe
	if ready(1) 'pick'
		match consumes m 'direct'
			nothing then break
			some(r) then r.fin()
		end 'direct'
	end 'pick' else 'other'
		match consumes m 'again'
			nothing then break
			some(r) then r.fin()
		end 'again'
	end 'other'
	return 0
end 'main'
```
```stdout
fin 4
```
```exitcode
0
```

<!-- test: a-behaviour-matches-its-own-linear-union-parameter-in-both-branches -->
The message parameter `m` is owned by the behaviour, which consumes it on whichever branch runs.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		nothing then break
		some(r) then r.fin()
	end 'which'
end 'settle'

service Desk has stopPolicy Drain
	var served as Code

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function serve(mutates self, consumes m Maybe, direct bool)
		self.served = 1
		if direct 'pick'
			match consumes m 'inline'
				nothing then break
				some(r) then r.fin()
			end 'inline'
		end 'pick' else 'other'
			settle(m)
		end 'other'
	end 'serve'
end 'Desk'

function main() returns ExitCode
	let desk = spawn Desk.create()
	try desk.serve(Maybe.some(Resp.create(5)), direct: true) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back, _) then settle(back)
			cancelled(back, _) then settle(back)
		end 'why'
	end 'refused'
	desk.stop()
	return 0
end 'main'
```
```stdout
fin 5
```
```exitcode
0
```

<!-- test: an-isolated-linear-local-moves-into-a-method-of-an-opened-isolated-receiver -->
`bx.eat(v)` opens `bx` for the call; `v` is an un-opened `isolated` local and `eat` owns its linear parameter, so `v` is moved, not opened, and its region joins the opened one.
```maxon
typealias Num = int(i64.min to i64.max)

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

union Sn
	ok
	notSent(r Rl)
end 'Sn'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'm'
		ok then return
		notSent(r) then r.fin(1)
	end 'm'
end 'useS'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Rl)
		r.fin(1)
	end 'eat'
end 'Bx'

function main() returns ExitCode
	useS(giveS(Rl.create(0)))
	let bx = Bx.create(0) as Bx
	let v = Rl.create(0) as Rl
	bx.eat(v)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-isolated-linear-local-moves-into-a-method-that-builds-a-union-around-it -->
The same move, with the method wrapping its parameter in a union it consumes.
```maxon
typealias Num = int(i64.min to i64.max)

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

union Sn
	ok
	notSent(r Rl)
end 'Sn'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'm'
		ok then return
		notSent(r) then r.fin(1)
	end 'm'
end 'useS'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Rl)
		useS(giveS(r))
	end 'eat'
end 'Bx'

function main() returns ExitCode
	let bx = Bx.create(0) as Bx
	let v = Rl.create(0) as Rl
	bx.eat(v)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-spawn-of-a-factory-that-cannot-throw-takes-a-linear-argument -->
`create` cannot throw, so the service always starts and its factory consumes `r`; `Rl` is closed, so `r` crosses whole.
```maxon
typealias Num = int(i64.min to i64.max)

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Rl'

service Starter has stopPolicy Drain
	var k as Num

	static function create(consumes r Rl) returns Self
		let c = r.code
		r.fin()
		return Self{k: c}
	end 'create'

	export function poke()
		print("poke {self.k}\n")
	end 'poke'
end 'Starter'

function main() returns ExitCode
	let r = Rl.create(3)
	let s = spawn Starter.create(r)
	try s.poke() otherwise ignore
	s.stop()
	return 0
end 'main'
```
```stdout
fin 3
poke 3
```
```exitcode
0
```

<!-- test: a-value-moved-into-a-spawn-argument-is-not-written-afterwards -->
A `Bx` moved into a union that a `spawn` takes is no longer `b`'s to write, so the write after the `spawn` reads a moved value.

```maxon
typealias Num = int(i64.min to i64.max)

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

function drain(consumes m Mp)
	match consumes m 'drained'
		m0(x) then x.fin()
		m1(y) then print("drained {y.n}\n")
	end 'drained'
end 'drain'

service Starter has stopPolicy Drain
	var k as Num

	static function create(consumes m Mp) returns Self
		drain(m)
		return Self{k: 0}
	end 'create'

	export function poke()
		print("poke {self.k}\n")
	end 'poke'
end 'Starter'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	let s = spawn Starter.create(m)
	try s.poke() otherwise ignore
	b.n = 2
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:54:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-refilled-on-every-lap-is-recovered-at-the-start-of-each-lap -->
Every value `w` holds at the loop's header is a fresh one nothing has read: the one before the loop and the one each lap assigns.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeIso(consumes b Bx)
end 'takeIso'

function main() returns ExitCode
	var w = Bx.create(1)
	var i = 0 as Num
	while i < 3 'l'
		takeIso(w)
		w = Bx.create(2)
		i = i + 1
	end 'l'
	w.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-local-moved-into-a-variable-on-every-lap-is-refused-on-the-next-lap -->
`w = keep` moves `keep` into `w`, so the second lap of the loop reads a moved `keep`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeIso(consumes b Bx)
end 'takeIso'

function main() returns ExitCode
	let keep = Bx.create(9)
	var w = Bx.create(1)
	var i = 0 as Num
	while i < 3 'l'
		takeIso(w)
		w = keep
		i = i + 1
	end 'l'
	w.n = 4
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:7: use of moved value 'keep': it was moved in an earlier iteration of this loop
```

<!-- test: a-value-sent-on-every-lap-is-not-sent-after-a-field-of-it-moved-out -->
A `Tp` sent on every lap and refilled, whose field `b` a lap moves into `h`, is no longer whole when the next lap sends it.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp is noncopyable
	var b as Bx

	static function create(n Num) returns Self
		return Self{b: Bx.create(n)}
	end 'create'
end 'Tp'

type Holder
	var k as Bx

	static function create() returns Self
		return Self{k: Bx.create(0)}
	end 'create'
end 'Holder'

service TpTaker has stopPolicy Drain
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var h = Holder.create()
	var t = Tp.create(1)
	var i = 0 as Num
	while i < 3 'laps'
		try s.take(t) otherwise ignore
		t = Tp.create(2)
		h.k = t.b
		i = i + 1
	end 'laps'
	h.k.n = 4
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:14: 't' lost 't.b', which was moved into field 'k' at line 48, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-unique-local-sent-in-an-inner-loop-is-accepted-when-every-outer-lap-refills-it-after-reading -->
Each outer lap reads what the last inner lap assigned and then assigns `t` a fresh value, so the value `h.k` names a part of is never sent.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp is noncopyable
	var b as Bx

	static function create(n Num) returns Self
		return Self{b: Bx.create(n)}
	end 'create'
end 'Tp'

type Holder
	var k as Bx

	static function create() returns Self
		return Self{k: Bx.create(0)}
	end 'create'
end 'Holder'

service TpTaker has stopPolicy Drain
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var h = Holder.create()
	var t = Tp.create(1)
	var i = 0 as Num
	while i < 3 'outer'
		var j = 0 as Num
		while j < 2 'inner'
			try s.take(t) otherwise ignore
			t = Tp.create(2)
			j = j + 1
		end 'inner'
		h.k = t.b
		t = Tp.create(3)
		i = i + 1
	end 'outer'
	h.k.n = 4
	print("{h.k.n}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-unique-local-sent-on-every-lap-and-refilled-with-a-fresh-value-crosses -->
Every value `t` holds at the header is fresh and unread when the lap sends it.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp is noncopyable
	var b as Bx

	static function create(n Num) returns Self
		return Self{b: Bx.create(n)}
	end 'create'
end 'Tp'

service TpTaker has stopPolicy Drain
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var t = Tp.create(1)
	var i = 0 as Num
	while i < 3 'laps'
		try s.take(t) otherwise ignore
		t = Tp.create(i)
		i = i + 1
	end 'laps'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-union-handed-to-a-callee-that-sends-it-is-not-handed-again -->
`relay` takes `s` `consumes`, so the second `relay(a, s: s)` reads a moved `s`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

union Sn
	ok
	notSent(r Rl)
end 'Sn'

service Hq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(mutates self, consumes s Sn)
		match consumes s 'm'
			ok then return
			notSent(r) then r.fin(1)
		end 'm'
	end 'takeS'
end 'Hq'

function relay(a Hq.handle, consumes s Sn)
	try a.takeS(s) otherwise (q) 'h'
		match consumes q 'x'
			serviceStopped(z) then drain(z)
			cancelled(z) then drain(z)
		end 'x'
	end 'h'
end 'relay'

function drain(consumes s Sn)
	match consumes s 'm'
		ok then return
		notSent(r) then r.fin(1)
	end 'm'
end 'drain'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let s = Sn.ok as Sn
	relay(a, s: s)
	relay(a, s: s)
	drain(Sn.notSent(Rl.create(1)))
	a.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:54:14: use of moved value 's': its ownership moved to parameter 's'
```

<!-- test: a-failed-sends-hand-back-goes-to-an-isolated-parameter-whatever-its-closure -->
`Reply` holds a plain `Box`, so its type is not closed, yet the binding a failed send hands back is an `isolated` one (ruling 45) and goes to an `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reply
	var box as Box
	var code as Count

	static function create(box Box, code Count) returns Self
		return Self{box: box.clone(), code: code}
	end 'create'
	function finish(destructs self)
	end 'finish'
end 'Reply'

service Taker has stopPolicy Drain
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Reply)
		r.finish()
	end 'take'
end 'Taker'

function settle(consumes r Reply)
	r.finish()
end 'settle'

function main() returns ExitCode
	let t = spawn Taker.create(0)
	try t.take(Reply.create(Box.create(1), code: 1)) otherwise (sendFailure) 'failed'
		match consumes sendFailure 'why'
			serviceStopped(r) then settle(r)
			cancelled(r) then settle(r)
		end 'why'
	end 'failed'
	print("sent\n")
	t.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sent
```

<!-- test: a-consumed-linear-union-falls-through-into-a-payload-free-arm -->
The `match` consumes `m` once: the `some` arm releases it and falls through, and the `nothing` arm, entered either way, releases nothing more.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	some(r Resp)
	nothing
end 'Maybe'

function settle(consumes m Maybe)
	match consumes m 'which'
		some(r) then r.fin() and fallthrough
		nothing then print("settled\n")
	end 'which'
end 'settle'

function main() returns ExitCode
	settle(Maybe.some(Resp.create(1)))
	settle(Maybe.nothing)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fin 1
settled
settled
```

<!-- test: a-handler-that-assigns-over-a-union-variable-is-refused -->
The body assigns the union variable and the handler assigns it again. Each assignment drops what the variable holds, whichever case that is, so both are refused.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Maybe
	nothing
	some(r Resp)
end 'Maybe'

enum Oops implements Error
	bad
end 'Oops'

function trouble() throws Oops
	throw Oops.bad
end 'trouble'

function settle(consumes m Maybe)
	match consumes m 'which'
		nothing then print("nothing\n")
		some(r) then r.fin()
	end 'which'
end 'settle'

function main() returns ExitCode
	var m = Maybe.nothing
	try 'body'
		m = Maybe.nothing
		trouble()
	end 'body' otherwise (e) 'handler'
		match e 'kind'
			bad then m = Maybe.some(Resp.create(6))
		end 'kind'
	end 'handler'
	settle(m)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:39:3: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: <fragment>:43:13: this assignment drops the value that 'm' holds, but 'Maybe' cannot be dropped ('Maybe' holds 'Resp' in the payload 'r' of its case 'some'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
```

<!-- test: a-value-sent-on-every-lap-of-a-for-loop-is-not-sent-after-a-field-of-it-moved-out -->
A `for` loop starts each lap where the last ended, as a `while` loop does: the field of `t` that a lap moved into `h.k` is lost to the next lap's send of `t`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp
	var b as Bx

	static function create(n Num) returns Self
		return Self{b: Bx.create(n)}
	end 'create'
end 'Tp'

type Holder
	var k as Bx

	static function create() returns Self
		return Self{k: Bx.create(0)}
	end 'create'
end 'Holder'

service TpTaker has stopPolicy Drain
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var h = Holder.create()
	var t = Tp.create(1)
	for i in 0 upto 3 'laps'
		try s.take(t) otherwise ignore
		t = Tp.create(i)
		h.k = t.b
	end 'laps'
	h.k.n = 4
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:45:14: 't' lost 't.b', which was moved into field 'k' at line 47, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-value-sent-in-an-inner-loop-is-not-sent-after-an-outer-lap-moved-a-field-of-it-out -->
The outer lap moves a field of `t` into `h.k` after the inner laps sent `t`, so the next outer lap's sends find `t` without it.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp
	var b as Bx

	static function create(n Num) returns Self
		return Self{b: Bx.create(n)}
	end 'create'
end 'Tp'

type Holder
	var k as Bx

	static function create() returns Self
		return Self{k: Bx.create(0)}
	end 'create'
end 'Holder'

service TpTaker has stopPolicy Drain
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var h = Holder.create()
	var t = Tp.create(1)
	var i = 0 as Num
	while i < 3 'outer'
		var j = 0 as Num
		while j < 2 'inner'
			try s.take(t) otherwise ignore
			t = Tp.create(2)
			j = j + 1
		end 'inner'
		h.k = t.b
		i = i + 1
	end 'outer'
	h.k.n = 4
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/linear-types/a-value-sent-in-an-inner-loop-is-not-sent-after-an-outer-lap-moved-a-field-of-it-out.maxon:48:15: 't' lost 't.b', which was moved into field 'k' at line 52, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
error E3102: specs/linear-types/a-value-sent-in-an-inner-loop-is-not-sent-after-an-outer-lap-moved-a-field-of-it-out.maxon:52:11: 't.b' was moved into field 'k' at line 52; assign 't.b' again before using it
```
