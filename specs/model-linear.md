---
feature: model-linear
status: experimental
keywords: [model, capmodel, region, capability]
category: semantics
---

# Linear values and finalizers

## Documentation

These cases are programs of the capmodel executable model, translated to Maxon by
`scripts/model-specs/generate.py` (`docs/SPECS.md`, "Model-derived specs") and pinned to the model's verdict on
linear types, finalizers and their hand-backs. A program the model accepts runs and exits 0; one it refuses fails to compile, with the diagnostic
the compiler gives. A case is written only where the compiler and the model agree, so the suite fails
the day the compiler stops agreeing with a verdict the model pinned. The rule set is `core-m3w-fa25`.

## Tests

<!-- test: model-finding-ad-match-window-both-arms -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `match-window-both-arms` of redteamAD/t10.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ub
	u0
	u1(b Box)
end 'Ub'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function useR(consumes r Rl)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let u = Ub.u1(Box.create(0)) as Ub
	let v = Rl.create(0) as Rl
	match u 'x1'
		u0 then useR(v)
		u1 then useS(giveS(v))
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-match-window-both-arms-gives -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `match-window-both-arms-giveS` of redteamAD/t10.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ub
	u0
	u1(b Box)
end 'Ub'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let u = Ub.u1(Box.create(0)) as Ub
	let v = Rl.create(0) as Rl
	match u 'x1'
		u0 then useS(giveS(v))
		u1 then useS(giveS(v))
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-state-window-reply-union-state -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `state-window-reply-union-state` of redteamAD/t10.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

service S
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	function go(consumes r Rl)
		useS(giveS(r))
	end 'go'

	export function bgo(consumes r Rl)
		self.go(r)
	end 'bgo'
end 'S'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let s = spawn S.create(0)
	try s.bgo(Rl.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-lit-no-window -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `lit-no-window` of redteamAD/t13.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let v = Rl.create(0) as Rl
	useS(Sn.notSent(v))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:31:18: cannot store an isolated 'Rl' into 'Sn.notSent.r', which holds a mutable 'Rl'; `merge` it first
```

<!-- test: model-finding-ad-h1-nomodify -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h1-nomodify` of redteamAD/t4.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let v = Rl.create(0) as Rl
	useS(giveS(v))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-v-match-window -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v-match-window` of redteamAD/t5.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ub
	u0
	u1(b Box)
end 'Ub'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function giveS(r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let u = Ub.u1(Box.create(0)) as Ub
	let v = Rl.create(0) as Rl
	match u 'x1'
		u0 then break
		u1 then useS(giveS(v))
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:49:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-finding-ad-oneopen-method -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `oneopen-method` of redteamAD/t7.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Rl)
		useS(giveS(r))
	end 'eat'
end 'Bx'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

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

<!-- test: model-finding-ad-oneopen-method-direct -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `oneopen-method-direct` of redteamAD/t7.txt, in capmodel `reggio/REPORTRTAD.txt`.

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
	let bx = Bx.create(0) as Bx
	let v = Rl.create(0) as Rl
	bx.eat(v)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-oneopen-method-local-union-let -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `oneopen-method-local-union-let` of redteamAD/t7.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Rl)
		let s = Sn.notSent(r)
		useS(s)
	end 'eat'
end 'Bx'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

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

<!-- test: model-finding-ad-oneopen-state-field-path -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `oneopen-state-field-path` of redteamAD/t7.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service S
	var k as Num
	var b as Bx

	static function create(k Num, consumes b Bx) returns Self
		return Self{k: k, b: b}
	end 'create'

	export function go(consumes r Rl)
		useS(giveS(r))
	end 'go'
end 'S'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let s = spawn S.create(0, b: Bx.create(0))
	try s.go(Rl.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-rec-list-drop-tail -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224, E4014. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `rec-list-drop-tail` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ll
	nil
	cons(h Rl, t Ll)
end 'Ll'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function drain(l Ll)
	match l 'x1'
		nil then break
		cons(h, _) then h.fin(1)
	end 'x1'
end 'drain'

function main() returns ExitCode
	drain(Ll.cons(Rl.create(1), t: Ll.cons(Rl.create(2), t: Ll.nil)))
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:7: type 'Ll' contains a reference cycle (via Ll → cons.t: Ll); recursive type references are not allowed
error E3224: <fragment>:25:3: the case 'cons' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-finding-ae-mutual-union-drop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224, E4014. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `mutual-union-drop` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union A
	a0
	a1(b B)
end 'A'

union B
	b0
	b1(a A, r Rl)
end 'B'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function drainA(a A)
	match a 'x1'
		a0 then break
		a1 then break
	end 'x1'
end 'drainA'

function main() returns ExitCode
	drainA(A.a1(B.b1(A.a0, r: Rl.create(1))))
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:7: type 'A' contains a reference cycle (via A → a1.b: B → b1.a: A); recursive type references are not allowed
error E3224: <fragment>:30:3: the case 'a1' carries the linear value 'b', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-finding-ae-union-method-plain -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SELF`; the compiler refuses it with E3224. Model program `union-method-plain` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)

	function isOk() returns Num
		match self 'x1'
			ok then return 1
			notSent then return 0
		end 'x1'
	end 'isOk'
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sn.notSent(Rl.create(1))
	_ = u.isOk()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:9:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-finding-ae-mixed-union-iso-nonlinear-arm-write -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `mixed-union-iso-nonlinear-arm-write` of redteamAE/p12.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Mx
	m0(x Rl)
	m1(y Bk)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bk
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
end 'Bk'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	var b = Bx.create(0)
	let u = Mx.m1(Bk.create(1))
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1 then b.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-mixed-union-iso-nonlinear-arm-move -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `mixed-union-iso-nonlinear-arm-move` of redteamAE/p12.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Mx
	m0(x Rl)
	m1(y Bk)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bk
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
end 'Bk'

function takeI(consumes b Bk)
end 'takeI'

function main() returns ExitCode
	let u = Mx.m1(Bk.create(1))
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeI(y.clone())
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-w-match-consume-in-one-call-open -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-ONECALL`; the compiler refuses it with E3201. Model program `w-match-consume-in-one-call-open` of redteamAE/p14.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Hd
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	function run(u Sn)
		match u 'x1'
			ok then break
			notSent(q) then useS(giveS(q))
		end 'x1'
	end 'run'
end 'Hd'

function giveS(r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let bx = Hd.create(0) as Hd
	let u = Sn.notSent(Rl.create(1))
	bx.run(u)
	return 0
end 'main'
```
```maxoncstderr
error E3201: <fragment>:51:9: 'u' is mutable outside 'bx'; a call into an isolated region takes values, immutable or isolated
```

<!-- test: model-finding-ae-match-in-loop-refill -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `match-in-loop-refill` of redteamAE/p15.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	var u = Sn.notSent(Rl.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		match consumes u 'x2'
			ok then break
			notSent(r) then r.fin(1)
		end 'x2'
		u = Sn.notSent(Rl.create(3))
		i = 0
	end 'w1'
	match consumes u 'x3'
		ok then break
		notSent(r) then r.fin(2)
	end 'x3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-match-call-temp -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `match-call-temp` of redteamAE/p15.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function mkS() returns Sn
	return Sn.notSent(Rl.create(0))
end 'mkS'

function main() returns ExitCode
	match consumes mkS() 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-rep-h2a-iso-payload-moved -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `rep-H2a-iso-payload-moved` of redteamAE/p20.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function giveH(consumes r Rl) returns Sh
	return Sh.held(r)
end 'giveH'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let v = giveH(Rl.create(3))
	match consumes v 'x1'
		none then break
		held(q) then useI(q)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-linear-union-method-self-twice -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SELF`; the compiler refuses it with E3224. Model program `linear-union-method-self-twice` of redteamAE/p23.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)

	function drop()
		match self 'x1'
			ok then break
			notSent(q) then q.fin(1)
		end 'x1'
	end 'drop'
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sn.notSent(Rl.create(1))
	u.drop()
	u.drop()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:9:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-finding-ae-record-method-linear-self-field-via-match -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `record-method-linear-self-field-via-match` of redteamAE/p23.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Hs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes s Sn)
		match consumes s 'x1'
			ok then break
			notSent(q) then q.fin(1)
		end 'x1'
	end 'eat'
end 'Hs'

function main() returns ExitCode
	let h = Hs.create(0)
	let u = Sn.notSent(Rl.create(1))
	h.eat(u)
	h.eat(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-finding-ae-arm-payload-pair-iso -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `arm-payload-pair-iso` of redteamAE/p25.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Tw
	none
	both(a Rl, b Rl)
end 'Tw'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Rl'

function use2(consumes a Rl, consumes b Rl)
	a.fin(1)
	b.fin(2)
end 'use2'

function main() returns ExitCode
	let u = Tw.both(Rl.create(1), b: Rl.create(2))
	match consumes u 'x1'
		none then break
		both(a, b) then use2(a, b: b)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-iso-payload-plain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `iso-payload-plain` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(0))
	match consumes u 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-iso-payload-iso-local -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `iso-payload-iso-local` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(0)) as Sh
	match consumes u 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-iso-payload-drop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `iso-payload-drop` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(0))
	match u 'x1'
		none then break
		held then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:26:3: the case 'held' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-finding-ae-iso-payload-two-matches -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `iso-payload-two-matches` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(0))
	match consumes u 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
	match consumes u 'x2'
		none then break
		held(r) then r.fin(2)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-finding-ae-iso-payload-return -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `iso-payload-return` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function unwrap(consumes u Sh) returns Rl
	match consumes u 'x1'
		none then return Rl.create(0)
		held(r) then return r
	end 'x1'
end 'unwrap'

function main() returns ExitCode
	let r = unwrap(Sh.held(Rl.create(1)))
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-iso-payload-return-nofin -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `iso-payload-return-nofin` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function unwrap(u Sh) returns Rl
	match u 'x1'
		none then return Rl.create(0)
		held(r) then return r
	end 'x1'
end 'unwrap'

function main() returns ExitCode
	_ = unwrap(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-finding-ae-iso-payload-break -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `iso-payload-break` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let u = Sh.held(Rl.create(0))
		match u 'x2'
			none then break
			held then break 'w1'
		end 'x2'
		i = 0
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:28:4: the case 'held' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-finding-ae-iso-payload-array-of-union -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `iso-payload-array-of-union` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias ShArray = Array with Sh

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let xs = ShArray.create(0)
	xs.push(Sh.held(Rl.create(0)))
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Sh' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-finding-ae-varpayload-iso-param-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `varpayload-iso-param-twice` of redteamAE/p7.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function giveH(consumes r Rl) returns Sh
	return Sh.held(r)
end 'giveH'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let v = giveH(Rl.create(3))
	match consumes v 'x1'
		none then break
		held(q) then useI(q)
	end 'x1'
	match consumes v 'x2'
		none then break
		held(q) then useI(q)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:8: use of moved value 'v': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-finding-ae-varpayload-plain-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `varpayload-plain-param` of redteamAE/p7.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function use(consumes r Rl)
	r.fin(1)
end 'use'

function main() returns ExitCode
	let v = Sh.held(Rl.create(3))
	match consumes v 'x1'
		none then break
		held(q) then use(q)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-varpayload-plain-param-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `varpayload-plain-param-twice` of redteamAE/p7.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function use(consumes r Rl)
	r.fin(1)
end 'use'

function main() returns ExitCode
	let v = Sh.held(Rl.create(3))
	match consumes v 'x1'
		none then break
		held(q) then use(q)
	end 'x1'
	match consumes v 'x2'
		none then break
		held(q) then use(q)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:8: use of moved value 'v': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-finding-ae-varpayload-iso-recv -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `varpayload-iso-recv` of redteamAE/p7.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function giveH(consumes r Rl) returns Sh
	return Sh.held(r)
end 'giveH'

function main() returns ExitCode
	let v = giveH(Rl.create(3))
	match consumes v 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-varpayload-iso-return -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `varpayload-iso-return` of redteamAE/p7.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function unwrap(consumes h Sh) returns Rl
	match consumes h 'x1'
		none then return Rl.create(0)
		held(q) then return q
	end 'x1'
end 'unwrap'

function main() returns ExitCode
	let r = unwrap(Sh.held(Rl.create(3)))
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-varpayload-iso-param-fn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `varpayload-iso-param-fn` of redteamAE/p8.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function giveH(consumes r Rl) returns Sh
	return Sh.held(r)
end 'giveH'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function eat(consumes h Sh)
	match consumes h 'x1'
		none then break
		held(q) then useI(q)
	end 'x1'
end 'eat'

function main() returns ExitCode
	eat(giveH(Rl.create(3)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-record-field-linear-inferred -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `record-field-linear-inferred` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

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

type Hold
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Hold'

function main() returns ExitCode
	_ = Hold.create(0)
	let r = Rl.create(1)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-array-linear-inferred -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `array-linear-inferred` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias RlArray = Array with Rl

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	_ = RlArray.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Rl' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-finding-ae-clone-linear-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `clone-linear-union` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let c = u.clone()
	match u 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
	match c 'x2'
		none then break
		held(r) then r.fin(2)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:24:10: 'Sh' is unique (its field 'r' holds a unique 'Rl') and cannot be cloned
```

<!-- test: model-finding-ae-freeze-linear-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `freeze-linear-union` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1)) as Sh
	_ = freeze(u)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:24:17: 'Sh' is unique (its field 'r' holds a unique 'Rl') and cannot be frozen
```

<!-- test: model-finding-ae-merge-linear-iso -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `merge-linear-iso` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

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

type Hold
	var keep as Rl

	static function create(keep Rl) returns Self
		return Self{keep: keep}
	end 'create'
end 'Hold'

function main() returns ExitCode
	let h = Hold.create(Rl.create(0))
	let r = Rl.create(1) as Rl
	// TODO: 'merge' region expressions are not supported in minimaxon
	h.keep = merge r
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:18:6: the field 'keep' holds a linear value, and a linear value lives only in locals, parameters and message arguments: a field would keep it past the code that must consume it
```

<!-- test: model-finding-ae-merge-linear-into-union -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `merge-linear-into-union` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Rl.create(1) as Rl
	// TODO: 'merge' region expressions are not supported in minimaxon
	let s = Sn.notSent(merge r)
	useS(s)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-merge-linear-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `merge-linear-twice` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Rl.create(1) as Rl
	// TODO: 'merge' region expressions are not supported in minimaxon
	let s = Sn.notSent(merge r)
	// TODO: 'merge' region expressions are not supported in minimaxon
	let t = Sn.notSent(merge r)
	useS(s)
	useS(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:27: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-finding-ae-freeze-linear-record -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `freeze-linear-record` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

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

function main() returns ExitCode
	let r = Rl.create(1) as Rl
	_ = freeze(r)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:19:17: 'Rl' is unique and cannot be frozen
```

<!-- test: model-finding-ae-clone-linear-record -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `clone-linear-record` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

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

function main() returns ExitCode
	let r = Rl.create(1)
	let c = r.clone()
	r.fin(1)
	c.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:19:10: 'Rl' is unique and cannot be cloned
```

<!-- test: model-hand-ab-t-send-arg-then-throw -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `t-send-arg-then-throw` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	try a.check(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-peek-in-arg -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-peek-in-arg` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	r.fin(r.peek())
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-fin-arg-self -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m-fin-arg-self` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self, o Q)
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.fin(q)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:8: 'q' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ab-m-fin-arg-other-moves -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-fin-arg-other-moves` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self, consumes o Resp)
		o.fin(1)
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	let r = Resp.create(0)
	q.fin(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-fin-arg-other-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m-fin-arg-other-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self, o Resp)
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	let r = Resp.create(0)
	q.fin(r)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:28:11: this drops 'o', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-m-fin-recv-moved-then-arg -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-fin-recv-moved-then-arg` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.fin(q.n)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-return-self -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-return-self` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function keep(consumes self) returns Q
		return self
	end 'keep'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	let q2 = q.keep()
	q2.fin()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-return-self-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m-return-self-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function keep(consumes self) returns Q
		return self
	end 'keep'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	_ = q.keep()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:23:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-m-fin-in-peek -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-fin-in-peek` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function pk()
		let c = Q.create(1)
		c.fin()
	end 'pk'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.pk()
	q.fin()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-destruct-then-use-self -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-destruct-then-use-self` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function fin(destructs self)
		let ignored1 = self.n
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:11: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-m-use-self-field-before -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-use-self-field-before` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.fin()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-self-moved-then-destruct -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-self-moved-then-destruct` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function g(destructs self)
		self.fin()
	end 'g'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.g()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:12: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-u-nested-union-dropped -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `u-nested-union-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Outer
	a(s Sent)
	b
end 'Outer'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let o = Outer.a(Sent.notSent(Resp.create(0)))
	match o 'x1'
		b then break
		a then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:35:3: the case 'a' carries the linear value 's', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ab-u-array-of-union -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `u-array-of-union` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias SentArray = Array with Sent

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	_ = SentArray.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Sent' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-hand-ab-u-union-method -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-union-method` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union W
	full(r Resp)
	empty

	function isFull() returns Num
		return 1
	end 'isFull'
end 'W'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let w = W.full(Resp.create(0))
	let z = w.isFull()
	match consumes w 'x1'
		empty then break
		full(r) then r.fin(z)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-u-union-method-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `u-union-method-drop` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union W
	full(r Resp)
	empty

	function isFull() returns Num
		return 1
	end 'isFull'
end 'W'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let w = W.full(Resp.create(0))
	_ = w.isFull()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops 'w', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-u-match-in-loop-break -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `u-match-in-loop-break` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let i = 1 as Num
	while i != 0 'w1'
		let s = giveS(Resp.create(0))
		match s 'x2'
			ok then break
			notSent then break 'w1'
		end 'x2'
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:36:4: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ab-u-match-scrut-expr -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-match-scrut-expr` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	match consumes giveS(Resp.create(0)) 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-u-match-scrut-expr-bare -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `u-match-scrut-expr-bare` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	match giveS(Resp.create(0)) 'x1'
		ok then break
		notSent then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:33:3: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ab-u-match-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-match-param` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function g(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'g'

function main() returns ExitCode
	g(giveS(Resp.create(0)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-u-match-param-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `u-match-param-drop` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function g(s Sent)
end 'g'

function main() returns ExitCode
	g(giveS(Resp.create(0)))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:30:10: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-u-return-union-from-arm -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-return-union-from-arm` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function g(consumes s Sent) returns Sent
	match consumes s 'x1'
		ok then return Sent.ok
		notSent(r) then return Sent.notSent(r)
	end 'x1'
end 'g'

function main() returns ExitCode
	useS(g(giveS(Resp.create(0))))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-u-union-ok-case-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-union-ok-case-only` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkOk() returns Sent
	return Sent.ok
end 'mkOk'

function main() returns ExitCode
	match consumes mkOk() 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-u-union-two-payloads-one -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `u-union-two-payloads-one` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Two
	both(a Resp, b Resp)
	none
end 'Two'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let t = Two.both(Resp.create(0), b: Resp.create(1))
	match t 'x1'
		none then break
		both(a, _) then a.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:30:3: the case 'both' carries the linear value 'b', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ab-u-union-same-name -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u-union-same-name` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Tw
	l(a Resp)
	r(a Resp)
end 'Tw'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let t = Tw.l(Resp.create(0))
	match consumes t 'x1'
		l(a) then a.fin(1)
		r(a) then a.fin(2)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handler-var -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `y-try-handler-var` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	let r = Resp.create(0) as Resp
	try a.check(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(2)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handback-original-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `y-try-handback-original-after` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	let r = Resp.create(0) as Resp
	try a.check(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(3)
		end 'x2'
	end 'h1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-y-try-handback-other-linear -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `y-try-handback-other-linear` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	let o = Resp.create(5)
	let r = Resp.create(0) as Resp
	try a.check(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(3)
		end 'x2'
	end 'h1'
	o.fin(1)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handback-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `y-try-handback-in-loop` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		let r = Resp.create(0) as Resp
		try a.check(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(b) then b.fin(3)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handback-loop-carried -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `y-try-handback-loop-carried` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Auth
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function check(consumes r Resp)
		r.fin(1)
	end 'check'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Auth'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Auth.create(0)
	let r = Resp.create(0) as Resp
	var i = 3 as Num
	while i != 0 'w1'
		try a.check(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(b) then b.fin(3)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:15: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-k-isolated-alias -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-isolated-alias` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = r as Resp
	a.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-k-isolated-from-iso -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-isolated-from-iso` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let a = r as Resp
	a.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-k-isolated-union-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `k-isolated-union-drop` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	_ = giveS(Resp.create(0)) as Sent
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-k-ret-immutable -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R4-RESULT`; the compiler refuses it with E3209. Model program `k-ret-immutable` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f() returns frozen with Resp
	return Resp.create(0)
end 'f'

function main() returns ExitCode
	_ = f()
	return 0
end 'main'
```
```maxoncstderr
error E3209: <fragment>:22:9: a return does not fit the declared result: 'Resp.create(0)' is mutable, the result is immutable; freeze it
```

<!-- test: model-hand-ab-min-temp-receiver -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `min-temp-receiver` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = mkR().peek()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:26:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-min-temp-field -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `min-temp-field` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	_ = Resp.create(0).code
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:22:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-min-discard-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `min-discard-var` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:24:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-s-slot-param-var -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `s-slot-param-var` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function eatM(mutates r Resp)
	r.fin(1)
end 'eatM'

function main() returns ExitCode
	var r = Resp.create(0)
	eatM(r)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:22:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ab-s-slot-param-var-after -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `s-slot-param-var-after` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function eatM(mutates r Resp)
	r.fin(1)
end 'eatM'

function main() returns ExitCode
	var r = Resp.create(0)
	eatM(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:22:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:28:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ab-s-slot-param-refill -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `s-slot-param-refill` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function eatM(mutates r Resp)
	r.fin(1)
end 'eatM'

function main() returns ExitCode
	var r = Resp.create(0)
	eatM(r)
	r = Resp.create(1)
	eatM(r)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:22:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ab-s-slot-param-two -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3102, E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `s-slot-param-two` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function eat2(mutates a Resp, mutates b Resp)
	a.fin(1)
	b.fin(2)
end 'eat2'

function main() returns ExitCode
	var r = Resp.create(0)
	eat2(r, b: r)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:22:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3102: <fragment>:28:13: 'r' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ab-f-for-body-linear-local -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-for-body-linear-local` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = BoxArray.create(0)
	a.push(Box.create(1))
	for _ in a 'f1'
		let r = Resp.create(0)
		r.fin(1)
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-for-break-linear -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `f-for-break-linear` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = BoxArray.create(0)
	a.push(Box.create(1))
	for _ in a 'f1'
		_ = Resp.create(0)
		break
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:3: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-f-for-continue-linear -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `f-for-continue-linear` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = BoxArray.create(0)
	a.push(Box.create(1))
	for _ in a 'f1'
		_ = Resp.create(0)
		continue
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:3: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-f-for-outer-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f-for-outer-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = BoxArray.create(0)
	a.push(Box.create(1))
	let r = Resp.create(0)
	for _ in a 'f1'
		r.fin(1)
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:35:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-for-outer-consume-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-for-outer-consume-after` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = BoxArray.create(0)
	a.push(Box.create(1))
	let r = Resp.create(0)
	for _ in a 'f1'
		let ignored1 = 0 as Num
	end 'f1'
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-for-return-outer -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `f-for-return-outer` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function f()
	let a = BoxArray.create(0)
	a.push(Box.create(1))
	let r = Resp.create(0)
	for _ in a 'f1'
		return
	end 'f1'
	r.fin(1)
end 'f'

function main() returns ExitCode
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:3: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-f-while-two-iterations -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f-while-two-iterations` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		if i != 0 'i2'
			r.fin(1)
		end 'i2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:4: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-var-refill-conditional -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f-while-var-refill-conditional` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		if i != 0 'i2'
			r = Resp.create(1)
		end 'i2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-var-refill-nonetwork -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-while-var-refill-nonetwork` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		r = Resp.create(1)
		i = lg(0)
	end 'w1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-while-break-after-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `f-while-break-after-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:24:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-f-while-break-before-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f-while-break-before-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let i = 2 as Num
	while i != 0 'w1'
		if i != 0 'i2'
			break
		end 'i2'
		r.fin(1)
	end 'w1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-cond-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f-while-cond-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function ckr(r Resp) returns Num
	r.fin(1)
	return 0
end 'ckr'

function main() returns ExitCode
	let r = Resp.create(0)
	while ckr(r) != 0 'w1'
		let ignored1 = 0 as Num
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:12: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-cond-fresh -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-while-cond-fresh` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function ckr(consumes r Resp) returns Num
	r.fin(1)
	return 0
end 'ckr'

function main() returns ExitCode
	while ckr(Resp.create(0)) != 0 'w1'
		let ignored1 = 0 as Num
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-nested-loop-break-outer -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-nested-loop-break-outer` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	var i = 1 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		var j = 1 as Num
		while j != 0 'w2'
			j = 0
			break
		end 'w2'
		r.fin(1)
		i = 0
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-loop-continue-after-consume -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-loop-continue-after-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		r.fin(1)
		i = lg(0)
		continue
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-loop-continue-before-consume-else -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `f-loop-continue-before-consume-else` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		i = lg(0)
		if 1 != 0 'i2'
			continue
		end 'i2'
		r.fin(1)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:4: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-f-match-arm-in-loop-continue -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `f-match-arm-in-loop-continue` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		i = lg(0)
		let s = giveS(Resp.create(0))
		match s 'x2'
			ok then break
			notSent then continue
		end 'x2'
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:41:4: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ab-s-handback-twice-one-full -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-handback-twice-one-full` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	let r = Resp.create(0) as Resp
	let q = Resp.create(1) as Resp
	try a.one(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(1)
		end 'x2'
	end 'h1'
	try a.one(q) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(b) then b.fin(2)
		end 'x4'
	end 'h3'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-handback-fresh-nested -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-handback-fresh-nested` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	try a.one(mkR()) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-handback-in-message-body -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-handback-in-message-body` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	try a.viaSelf(a.handle) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-handback-send-to-stopped -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-handback-send-to-stopped` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	try a.touch() otherwise ignore
	try a.touch() otherwise ignore
	try a.touch() otherwise ignore
	try a.one(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-state-method-eat -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-state-method-eat` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	try a.useState() otherwise ignore
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-state-method-mk -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-state-method-mk` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mk() returns Resp
		return Resp.create(0)
	end 'mk'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	export function one(consumes r Resp)
		r.fin(1)
	end 'one'

	export function mix(x Num, consumes r Resp, y Num, consumes s Resp)
		r.fin(x)
		s.fin(y)
	end 'mix'

	export function rx(consumes r Resp, x Num)
		r.fin(x)
	end 'rx'

	export function two(consumes r Resp, consumes q Resp)
		r.fin(1)
		q.fin(2)
	end 'two'

	export function touch(mutates self)
		self.n = 1
	end 'touch'

	export function viaSelf(me Sv.handle)
		try me.one(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(b) then b.fin(9)
			end 'x2'
		end 'h1'
	end 'viaSelf'

	export function useState()
		self.eat(Resp.create(0))
	end 'useState'

	export function useState2()
		let r = self.mk()
		r.fin(1)
	end 'useState2'

	export function touch2(mutates self)
		self.n = 2
	end 'touch2'
end 'Sv'

function main() returns ExitCode
	let a = spawn Sv.create(0)
	try a.useState2() otherwise ignore
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-merge-linear -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-merge-linear` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	// TODO: 'merge' region expressions are not supported in minimaxon
	let q = merge r
	q.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-merge-linear-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-merge-linear-use` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	// TODO: 'merge' region expressions are not supported in minimaxon
	_ = merge r
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-s-merge-drop -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-merge-drop` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	// TODO: 'merge' region expressions are not supported in minimaxon
	_ = merge r
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:24:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-s-freeze-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `s-freeze-union` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let s = giveS(Resp.create(0)) as Sent
	_ = freeze(s)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:32:17: 'Sent' is unique (its field 'r' holds a unique 'Resp') and cannot be frozen
```

<!-- test: model-hand-ab-s-reassign-after-move-in-branch -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-reassign-after-move-in-branch` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin(1)
	if lg(1) != 0 'i1'
		r = Resp.create(1)
	end 'i1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-s-reassign-after-move-branch-ok -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-reassign-after-move-branch-ok` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin(1)
	if lg(1) != 0 'i1'
		r = Resp.create(1)
	end 'i1' else 'e2'
		r = Resp.create(2)
	end 'e2'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-consume-in-branch-refill-after -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-consume-in-branch-refill-after` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
	end 'i1'
	r = Resp.create(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-s-conditional-move-then-assign -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-conditional-move-then-assign` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
	end 'i1'
	r = Resp.create(2)
	r.fin(3)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-s-while-assign -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-while-assign` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		r = Resp.create(2)
		i = lg(0)
	end 'w1'
	r.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-two-vars-aliased-by-union -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-two-vars-aliased-by-union` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let s = giveS(r)
	r.fin(1)
	useS(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-s-shadow-in-nested-block -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-shadow-in-nested-block` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		let r = Resp.create(1)
		r.fin(2)
	end 'i1'
	r.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-shadow-in-nested-block-both-consumed-by-name -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-shadow-in-nested-block-both-consumed-by-name` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		let r = Resp.create(1)
		r.fin(2)
	end 'i1' else 'e2'
		r.fin(4)
	end 'e2'
	r.fin(3)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-s-shadow-then-outer-moved-inside -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-shadow-then-outer-moved-inside` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
		let r = Resp.create(1)
		r.fin(2)
	end 'i1' else 'e2'
		r.fin(4)
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-while-body-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-while-body-shadow` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 1 as Num
	while i != 0 'w1'
		let r = Resp.create(1)
		r.fin(2)
		i = 0
	end 'w1'
	r.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-two-scopes-same-name-sequence -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-two-scopes-same-name-sequence` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	if lg(1) != 0 'i1'
		let r = Resp.create(0)
		r.fin(1)
	end 'i1'
	if lg(1) != 0 'i2'
		_ = Resp.create(0)
	end 'i2'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-r-temp-union-field -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `r-temp-union-field` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union W
	full(r Resp)
	empty

	function isFull() returns Num
		return 1
	end 'isFull'
end 'W'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	_ = W.full(Resp.create(0)).isFull()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:30:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-r-temp-as-arg-peek -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `r-temp-as-arg-peek` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function pk(r Resp) returns Num
	return r.peek()
end 'pk'

function main() returns ExitCode
	_ = pk(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:22:2: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-r-return-self -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SELF`; the compiler refuses it with E3224. Model program `r-return-self` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Me2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function me() returns Me2
		return self
	end 'me'
end 'Me2'

function main() returns ExitCode
	let m = Me2.create(0)
	let a = m.me()
	a.fin()
	m.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:16:10: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ab-d-let-underscore-field -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `d-let-underscore-field` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-d-let-underscore-passr -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `d-let-underscore-passR` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passR(r Resp) returns Resp
	return r
end 'passR'

function main() returns ExitCode
	let r = Resp.create(0)
	_ = passR(r)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:28:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-d-cond-var-fresh -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `d-cond-var-fresh` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let a = Resp.create(0)
	let c = (a if 1 != 0 else Resp.create(1))
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:23:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-d-two-args-same -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `d-two-args-same` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function twoR(a Resp, b Resp)
	a.fin(1)
	b.fin(2)
end 'twoR'

function main() returns ExitCode
	let r = Resp.create(0)
	twoR(r, b: r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:13: 'r' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ab-d-assign-passr -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `d-assign-passr` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passR(consumes r Resp) returns Resp
	return r
end 'passR'

function main() returns ExitCode
	var r = Resp.create(0)
	r = passR(r)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-d-assign-from-other -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `d-assign-from-other` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	var r = Resp.create(0)
	let q = Resp.create(1)
	r = q
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:24:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-d-assign-from-other-moved -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `d-assign-from-other-moved` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	var r = Resp.create(0)
	let q = Resp.create(1)
	r.fin(1)
	r = q
	q.fin(2)
	r.fin(3)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:2: use of moved value 'q': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-let-alias-then-both -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `d-let-alias-then-both` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = r
	r.fin(1)
	a.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-param-alias-callee -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `d-param-alias-callee` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let u = giveS(r)
	let w = giveS(r)
	useS(u)
	useS(w)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:16: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-iter-bind-loop-var -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `d-iter-bind-loop-var` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		let q = r
		q.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:11: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-d-consume-in-cond-expr -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `d-consume-in-cond-expr` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passR(r Resp) returns Resp
	return r
end 'passR'

function main() returns ExitCode
	let r = Resp.create(0)
	_ = (1 if passR(r).peek() != 0 else 2)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-d-cond-throw-arm-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `d-cond-throw-arm-consume` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function passR(r Resp) returns Resp
	return r
end 'passR'

function main() returns ExitCode
	let r = Resp.create(0)
	_ = (passR(r).peek() if lg(1) != 0 else 2)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:27: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-d-cond-arm-moves-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `d-cond-arm-moves-var` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function passR(r Resp) returns Resp
	return r
end 'passR'

function main() returns ExitCode
	let r = Resp.create(0)
	_ = (passR(r).peek() if lg(0) != 0 else 2)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-cond-arm-moves-var-handled -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `d-cond-arm-moves-var-handled` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passR(r Resp) returns Resp
	return r
end 'passR'

function g(k Num)
	let r = Resp.create(0)
	_ = (passR(r).peek() if k != 0 else 2)
end 'g'

function main() returns ExitCode
	g(0)
	g(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:27: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-m-spawn-fails-linear-live -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-spawn-fails-linear-live` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sfn
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Sfn'

function g(c Num)
	let r = Resp.create(0)
	let sfn = spawn Sfn.create(c)
	r.fin(1)
	sfn.handle.shutdown()
	sfn.wait()
end 'g'

function main() returns ExitCode
	g(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-send-fails-linear-live -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-send-fails-linear-live` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Sfn
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function m(mutates self)
		self.n = 1
	end 'm'
end 'Sfn'

function g()
	let r = Resp.create(0)
	let s = spawn Sfn.create(0)
	try s.m() otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	r.fin(1)
	s.handle.shutdown()
	s.wait()
end 'g'

function main() returns ExitCode
	g()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-two-finalizers -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `fz-two-finalizers` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function f1(destructs self)
	end 'f1'
	function f2(destructs self)
	end 'f2'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.f1()
	q.f2()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: use of moved value 'q': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-fz-two-finalizers-branches -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fz-two-finalizers-branches` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function f1(destructs self)
	end 'f1'
	function f2(destructs self)
	end 'f2'
end 'Q'

function g(c Num)
	let q = Q.create(0)
	if c != 0 'i1'
		q.f1()
	end 'i1' else 'e2'
		q.f2()
	end 'e2'
end 'g'

function main() returns ExitCode
	g(0)
	g(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-finalizer-recursive -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fz-finalizer-recursive` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, k Num)
		if k != 0 'i1'
			self.f(0)
		end 'i1'
	end 'f'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.f(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-finalizer-recursive-both -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `fz-finalizer-recursive-both` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, k Num)
		if k != 0 'i1'
			self.f(0)
		end 'i1'
	end 'f'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.f(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:12: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-fz-finalizer-fields-linear -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `fz-finalizer-fields-linear` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function f(destructs self, r Resp)
	end 'f'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.f(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:28:11: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ab-fz-destruct-self-not-last -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fz-destruct-self-not-last` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, consumes r Resp)
		r.fin(1)
	end 'f'
end 'Q'

function main() returns ExitCode
	let q = Q.create(0)
	q.f(Resp.create(0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-consuming-in-record-other -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fz-consuming-in-record-other` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type B
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function f(destructs self)
	end 'f'
end 'B'

type A
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, consumes b B)
		b.f()
	end 'f'
end 'A'

function main() returns ExitCode
	let a = A.create(0)
	let b = B.create(1)
	a.f(b)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-linear-record-with-int-fields-clone -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `fz-linear-record-with-int-fields-clone` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let c = r.clone()
	r.fin(1)
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:23:10: 'Resp' is unique and cannot be cloned
```

<!-- test: model-hand-ac-fin-return-before -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `fin-return-before` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, k Num)
		if k != 0 'i1'
			return
		end 'i1'
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:13:4: this drops 'self', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-fin-loop-destruct -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `fin-loop-destruct` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function f(destructs self)
		var i = 2 as Num
		while i != 0 'w1'
			i = lg(0)
		end 'w1'
	end 'f'
end 'Fz'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:13: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-fin-use-after-destruct -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `fin-use-after-destruct` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function f(destructs self) returns Num
		return self.n
	end 'f'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	_ = t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:10: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-fin-self-into-union -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-self-into-union` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Hs
	none
	h(q Fz)
end 'Hs'

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self)
		let s = Hs.h(self)
		match consumes s 'x1'
			none then break
			h(q) then q.g()
		end 'x1'
	end 'f'
	function g(destructs self)
	end 'g'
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

<!-- test: model-hand-ac-fin-self-into-union-dropped -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `fin-self-into-union-dropped` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Hs
	none
	h(q Fz)
end 'Hs'

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self)
		_ = Hs.h(self)
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:16:11: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-fin-self-to-fn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-self-to-fn` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self)
		useFz(self)
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function useFz(consumes t Fz)
	t.g()
end 'useFz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-self-to-fn-nonconsuming -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `fin-self-to-fn-nonconsuming` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self)
		useFz(self)
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function useFz(t Fz)
end 'useFz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:20:10: this drops 't', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-fin-self-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-self-send` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Hq.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.g()
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Fz)
		t.g()
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let t = Fz.create(0)
	t.f(a)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-self-send-drop-handler -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `fin-self-send-drop-handler` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Hq.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped then break
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Fz)
		t.g()
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let t = Fz.create(0)
	t.f(a)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:14:5: the case 'mailboxFull' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-fin-recv-other-instance -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-recv-other-instance` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, consumes o Fz)
		o.g()
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f(Fz.create(1))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-method-returns-self-moved -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-method-returns-self-moved` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self) returns Fz
		return self
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	let u = t.f()
	u.g()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-method-returns-self-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `fin-method-returns-self-dropped` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self) returns Fz
		return self
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	_ = t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:23:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-fin-method-returns-self-chain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-method-returns-self-chain` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self) returns Fz
		return self
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	Fz.create(0).f().f().g()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-nonconsuming-with-self-peek -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fin-nonconsuming-with-self-peek` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function pk() returns Num
		return self.n
	end 'pk'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	_ = t.pk()
	_ = t.pk()
	t.g()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-two-linear-two-names -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `hb-two-linear-two-names` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service H2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function two(a Resp, b Resp)
		a.fin(1)
		b.fin(1)
	end 'two'
end 'H2'

function main() returns ExitCode
	let s = spawn H2.create(0)
	try s.two(Resp.create(0), b: Resp.create(1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q, _) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:38:4: the case 'mailboxFull' carries the linear value 'b', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-hb-nonlinear-first-one-name -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-nonlinear-first-one-name` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service H2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function m(nV Num, consumes a Resp)
		a.fin(1)
	end 'm'
end 'H2'

function main() returns ExitCode
	let s = spawn H2.create(0)
	try s.m(1, a: Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-refill-var-in-handler -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `hb-refill-var-in-handler` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then r = q
		end 'x2'
	end 'h1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:38:28: cannot store an isolated 'Resp' into 'r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-hb-refill-var-in-handler-no-use -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `hb-refill-var-in-handler-no-use` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then r = q
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:38:28: cannot store an isolated 'Resp' into 'r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-hb-loop-refill -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `hb-loop-refill` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match sendFailure 'x3'
				serviceStopped(q) then r = q
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:44:29: cannot store an isolated 'Resp' into 'r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-hb-send-in-loop-fresh -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-send-in-loop-fresh` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		try a.take(Resp.create(0)) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then q.fin(1)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-handler-breaks -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `hb-handler-breaks` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		try a.take(Resp.create(0)) otherwise (sendFailure) 'h2'
			match sendFailure 'x3'
				serviceStopped then break
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:43:5: the case 'mailboxFull' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-hb-handler-returns -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `hb-handler-returns` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function f(a Hq.handle)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then return
		end 'x2'
	end 'h1'
end 'f'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	f(a)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:36:4: the case 'mailboxFull' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-hb-union-arg -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-union-arg` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(consumes s Sent)
		match consumes s 'x1'
			ok then break
			notSent(r) then r.fin(1)
		end 'x1'
	end 'takeS'
end 'Hq'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	try a.takeS(giveS(Resp.create(0))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then useS(q)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-union-arg-handler-drops -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `hb-union-arg-handler-drops` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(s Sent)
		match s 'x1'
			ok then break
			notSent(r) then r.fin(1)
		end 'x1'
	end 'takeS'
end 'Hq'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	try a.takeS(giveS(Resp.create(0))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:49:4: the case 'mailboxFull' carries the linear value 's', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-hb-send-twice-same-var -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-send-twice-same-var` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:13: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-send-var-then-peek -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-send-var-then-peek` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-send-in-behaviour -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-send-in-behaviour` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle)
		try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.fin(1)
			end 'x2'
		end 'h1'
	end 'go'
end 'Kq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let k = spawn Kq.create(0)
	try k.go(a.handle) otherwise ignore
	k.handle.shutdown()
	k.wait()
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-send-param-in-behaviour -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-send-param-in-behaviour` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle, consumes r Resp)
		try a.take(r) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.fin(1)
			end 'x2'
		end 'h1'
	end 'go'
end 'Kq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let k = spawn Kq.create(0)
	try k.go(a.handle, r: Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-forward-param-no-handler-consume -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `hb-forward-param-no-handler-consume` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle, r Resp)
		try a.take(r) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped then break
			end 'x2'
		end 'h1'
	end 'go'
end 'Kq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let k = spawn Kq.create(0)
	try k.go(a.handle, r: Resp.create(0)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:43:5: the case 'mailboxFull' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-ub-while-cond-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-while-cond-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	var i = 2 as Num
	while mkR().peek() != 0 'w1'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-union-nonlinear-from-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-union-nonlinear-from-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Wi
	w(n Num)
	e
end 'Wi'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = Wi.w(mkR().peek())
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-cond-cond-arms -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-cond-cond-arms` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = (mkR() if 1 != 0 else mkR()).peek()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:26:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-send-operand-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-send-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Pk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function m(x Num)
		self.n = x
	end 'm'
end 'Pk'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let p = spawn Pk.create(0)
	try p.m(mkR().peek()) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:39:8: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-await-operand-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-await-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Pk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function m(x Num) returns Num
		return x
	end 'm'
end 'Pk'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let p = spawn Pk.create(0)
	_ = try await p.m(mkR().peek()) otherwise panic("send failed")
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:39:22: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-spawn-operand-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-spawn-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Pk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Pk'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = spawn Pk.create(mkR().peek())
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:19: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-new-operand-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-new-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = Box.create(mkR().peek())
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-for-iterable-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-for-iterable-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let a = NumArray.create(0)
	for _ in a 'f1'
		_ = mkR().peek()
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:29:3: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-return-temp-receiver -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `ub-return-temp-receiver` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f() returns Num
	return Resp.create(0).code
end 'f'

function main() returns ExitCode
	_ = f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:22:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-ub-return-union-temp-ok -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ub-return-union-temp-ok` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function f() returns Sent
	return giveS(Resp.create(0))
end 'f'

function main() returns ExitCode
	useS(f())
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-ub-array-of-linear -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `ub-array-of-linear` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias RespArray = Array with Resp

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let a = RespArray.create(0)
	a.push(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Resp' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-hand-ac-ub-array-of-linear-union -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `ub-array-of-linear-union` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias SentArray = Array with Sent

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let a = SentArray.create(0)
	a.push(Sent.ok)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Sent' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-hand-ac-wc-underscore-binding -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `wc-underscore-binding` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	match s 'x1'
		ok then break
		notSent then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:34:3: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-wc-underscore-binding-two -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `wc-underscore-binding-two` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Pair
	none
	both(a Resp, b Resp)
end 'Pair'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let p = Pair.both(Resp.create(0), b: Resp.create(1))
	match p 'x1'
		none then break
		both then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:30:3: the case 'both' carries the linear value 'a', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-wc-underscore-handler -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `wc-underscore-handler` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq5
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq5'

function main() returns ExitCode
	let a = spawn Hq5.create(0)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped then break
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match sendFailure 'x6'
			serviceStopped then break
		end 'x6'
	end 'h5'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:37:4: the case 'mailboxFull' carries the linear value 't', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-wc-underscore-let -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-underscore-let` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	_ = Resp.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:23:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-underscore-let-call -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-underscore-let-call` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = mkR()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-underscore-let-iso-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-underscore-let-iso-var` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:24:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-underscore-let-union -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-underscore-let-union` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	_ = giveS(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-non-exhaustive-no-linear-case -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `wc-non-exhaustive-no-linear-case` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		notSent(r) then r.fin(1)
		ok then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-wc-non-exhaustive-ok-value -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `wc-non-exhaustive-ok-value` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let s = Sent.ok
	match consumes s 'x1'
		notSent(r) then r.fin(1)
		ok then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-wc-match-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `wc-match-in-loop` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	var i = 3 as Num
	while i != 0 'w1'
		match consumes giveS(Resp.create(0)) 'x2'
			ok then break
			notSent(r) then r.fin(1)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-wc-match-arm-assign-scrutinee-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `wc-match-arm-assign-scrutinee-var` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	var s = giveS(Resp.create(0))
	match s 'x1'
		ok then break
		notSent(r) then s = giveS(r)
	end 'x1'
	match s 'x2'
		ok then break
		notSent(r) then r.fin(1)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:8: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-wc-match-var-arm-refill-path -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `wc-match-var-arm-refill-path` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	var s = giveS(Resp.create(0))
	match s 'x1'
		ok then s = Sent.ok
		notSent(r) then r.fin(1)
	end 'x1'
	useS(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:43:7: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-wc-match-two-vars-same-arm-names -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `wc-match-two-vars-same-arm-names` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(5)
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-wc-match-on-param-union-linear-returned -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `wc-match-on-param-union-linear-returned` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function unwrap(consumes s Sent) returns Resp
	match consumes s 'x1'
		ok then return Resp.create(0)
		notSent(r) then return r
	end 'x1'
end 'unwrap'

function main() returns ExitCode
	let r = unwrap(giveS(Resp.create(1)))
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-wc-match-on-param-union-linear-returned-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-match-on-param-union-linear-returned-dropped` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function unwrap(s Sent) returns Resp
	match s 'x1'
		ok then return Resp.create(0)
		notSent(r) then return r
	end 'x1'
end 'unwrap'

function main() returns ExitCode
	_ = unwrap(giveS(Resp.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:39:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-return-in-arm-leaves-other-payload -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-return-in-arm-leaves-other-payload` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function f(s Sent, t Sent)
	match s 'x1'
		ok then return
		notSent(r) then r.fin(1)
	end 'x1'
	useS(t)
end 'f'

function main() returns ExitCode
	f(Sent.ok, t: Sent.ok)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:11: this drops 't', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-send-linear-without-handback -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `wc-send-linear-without-handback` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq5
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq5'

function main() returns ExitCode
	let a = spawn Hq5.create(0)
	try a.take(Resp.create(0)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-wc-spawn-linear-arg -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `wc-spawn-linear-arg` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq6
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Hq6'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	_ = spawn Hq6.create(mkR().peek())
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:20: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sw-merge-linear -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sw-merge-linear` of redteamAC.hand_ac15, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	_ = Box.create(0)
	// TODO: 'merge' region expressions are not supported in minimaxon
	_ = merge r
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:33:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sw-clone-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `sw-clone-union` of redteamAC.hand_ac15, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	let c = s.clone()
	useS(s)
	useS(c)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:39:10: 'Sent' is unique (its field 'r' holds a unique 'Resp') and cannot be cloned
```

<!-- test: model-hand-ac-ua-spawn-and-exit-with-pending-handback -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ua-spawn-and-exit-with-pending-handback` of redteamAC.hand_ac18, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq9
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq9'

function main() returns ExitCode
	let a = spawn Hq9.create(0)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-li-use-then-fin -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-use-then-fin` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useR(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-use-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-use-twice` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useR(r)
	useR(r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:7: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-useri-then-fin -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-useRI-then-fin` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useRI2(consumes r Resp)
	r.fin(1)
end 'useRI2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useRI2(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-useri-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-useRI-twice` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useRI2(consumes r Resp)
	r.fin(1)
end 'useRI2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useRI2(r)
	useRI2(r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:9: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-use-no-more -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `li-use-no-more` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useR(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-li-pass-then-fin -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-pass-then-fin` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passRI(consumes r Resp) returns Resp
	return r
end 'passRI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let q = passRI(r)
	r.fin(1)
	q.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-pass-bound-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-pass-bound-twice` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function passRI(consumes r Resp) returns Resp
	return r
end 'passRI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let q = passRI(r)
	let w = passRI(r)
	q.fin(1)
	w.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:17: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-peek-fin-then-fin -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-peek-fin-then-fin` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function peekRI(consumes r Resp) returns Num
	let z = r.peek()
	r.fin(1)
	return z
end 'peekRI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let z = peekRI(r)
	r.fin(z)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-in-loop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-in-loop` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function useR(r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	var i = 2 as Num
	while i != 0 'w1'
		useR(r)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:8: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-li-in-if -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-in-if` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	if 1 != 0 'i1'
		useR(r)
	end 'i1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-method-consume -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-method-consume` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useBoth(consumes r Resp, consumes q Resp)
	r.fin(1)
	q.fin(2)
end 'useBoth'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useBoth(r, q: r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:16: 'r' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ac-li-param-forward -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-param-forward` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function fw(consumes r Resp)
	useR(r)
	r.fin(1)
end 'fw'

function main() returns ExitCode
	fw(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:27:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-li-param-forward-once -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `li-param-forward-once` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function fw(consumes r Resp)
	useR(r)
end 'fw'

function main() returns ExitCode
	fw(Resp.create(0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-li-union-lend -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `li-union-lend` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useSI(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useSI'

function main() returns ExitCode
	let s = giveS(Resp.create(0)) as Sent
	useSI(s)
	useSI(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:8: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-iso-var -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-iso-var` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-iso-var-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-var-twice` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:13: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-iso-var-use-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-var-use-after` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-iso-refill -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-refill` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then r = q
		end 'x2'
	end 'h1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-iso-refill-no-use -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `hb-iso-refill-no-use` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then r = q
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:36:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-hb-iso-loop-refill -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-loop-refill` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0) as Resp
	var i = 2 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then r = q
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:14: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-hb-iso-loop-refill-final -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-loop-refill-final` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0) as Resp
	var i = 2 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then r = q
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:14: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-hb-iso-handler-consume-then-sender-consume -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-handler-consume-then-sender-consume` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-hb-iso-handler-names-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-iso-handler-names-shadow` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-iso-handler-shadow-then-use -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `hb-iso-handler-shadow-then-use` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0) as Resp
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-loop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-loop` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	var i = 1 as Num
	while i != 0 'w1'
		useR(r)
		i = 0
	end 'w1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:8: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-min-h1-call-result -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-call-result` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function mkI() returns Resp
	return Resp.create(0)
end 'mkI'

function main() returns ExitCode
	let r = mkI()
	useR(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-behaviour -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-behaviour` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes r Resp)
		useR(r)
		r.fin(1)
	end 'go'
end 'Kq'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let k = spawn Kq.create(0)
	try k.go(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-finalizer -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-finalizer` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(destructs self, consumes r Resp)
		useR(r)
		r.fin(1)
	end 'f'
end 'Fz'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-recursion -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-recursion` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f1(r Resp, c Num)
	if c != 0 'i1'
		g1(r, c: 0)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'f1'

function g1(r Resp, c Num)
	f1(r, c: c)
end 'g1'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	f1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-control-plain -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-control-plain` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0)
	useR(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-min-h1-control-iso-param -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `min-h1-control-iso-param` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useRI(consumes r Resp)
	r.fin(1)
end 'useRI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useRI(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-call-result-iso -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-call-result-iso` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function mkI2() returns Resp
	return Resp.create(0)
end 'mkI2'

function main() returns ExitCode
	let r = mkI2()
	useR(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-method-arg -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-method-arg` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Eat
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	function eat2(consumes r Resp, x Num)
		r.fin(x)
	end 'eat2'

	function wrap(consumes r Resp) returns Sent
		return giveS(r)
	end 'wrap'
end 'Eat'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let e = Eat.create(0)
	let r = Resp.create(0) as Resp
	e.eat(r)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:54:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-method-arg2 -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-method-arg2` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Eat
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	function eat2(consumes r Resp, x Num)
		r.fin(x)
	end 'eat2'

	function wrap(consumes r Resp) returns Sent
		return giveS(r)
	end 'wrap'
end 'Eat'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let e = Eat.create(0)
	let r = Resp.create(0) as Resp
	e.eat2(r, x: 1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:54:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-method-wrap-union -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-method-wrap-union` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Eat
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	function eat2(consumes r Resp, x Num)
		r.fin(x)
	end 'eat2'

	function wrap(consumes r Resp) returns Sent
		return giveS(r)
	end 'wrap'
end 'Eat'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let e = Eat.create(0)
	let r = Resp.create(0) as Resp
	let s = e.wrap(r)
	useS(s)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:62:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-wrap-fn-union -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-wrap-fn-union` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function wrapI(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'wrapI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let s = wrapI(r)
	useS(s)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-wrap-fn-union-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-wrap-fn-union-twice` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function wrapI(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'wrapI'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let s = wrapI(r)
	let t = wrapI(r)
	useS(s)
	useS(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:16: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-union-var -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-union-var` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS2(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS2'

function main() returns ExitCode
	let s = giveS(Resp.create(0)) as Sent
	useS2(s)
	useS2(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:8: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-union-var-match-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-union-var-match-after` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS2(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS2'

function main() returns ExitCode
	let s = giveS(Resp.create(0)) as Sent
	useS2(s)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:8: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-in-if-both-arms -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ld-in-if-both-arms` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	if 1 != 0 'i1'
		useR(r)
	end 'i1' else 'e2'
		useR(r)
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-ld-in-if-lent-else-fin -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ld-in-if-lent-else-fin` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	if 1 != 0 'i1'
		useR(r)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-ld-in-if-lent-else-fin-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-in-if-lent-else-fin-after` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	if 1 != 0 'i1'
		useR(r)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-param-forward-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-param-forward-twice` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function fw(consumes r Resp)
	useR(r)
	useR(r)
end 'fw'

function main() returns ExitCode
	fw(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:27:7: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-behaviour-param-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-behaviour-param-twice` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes r Resp)
		useR(r)
		useR(r)
	end 'go'
end 'Kq'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let k = spawn Kq.create(0)
	try k.go(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:8: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ld-for-array-lend -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ld-for-array-lend` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function useR(r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let a = BoxArray.create(0)
	a.push(Box.create(1))
	let r = Resp.create(0) as Resp
	for _ in a 'f1'
		useR(r)
	end 'f1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:8: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-sm-behaviour-self-method -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `sm-behaviour-self-method` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eatM(consumes r Resp)
		r.fin(1)
	end 'eatM'

	export function go(consumes r Resp)
		self.eatM(r)
		r.fin(2)
	end 'go'

	export function go1(consumes r Resp)
		self.eatM(r)
	end 'go1'

	export function go2(consumes r Resp)
		useR(r)
		_ = r.peek()
	end 'go2'
end 'Kb'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let k = spawn Kb.create(0)
	try k.go(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
error E3102: <fragment>:43:11: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-sm-behaviour-self-method-once -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `sm-behaviour-self-method-once` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eatM(consumes r Resp)
		r.fin(1)
	end 'eatM'

	export function go(consumes r Resp)
		self.eatM(r)
		r.fin(2)
	end 'go'

	export function go1(consumes r Resp)
		self.eatM(r)
	end 'go1'

	export function go2(consumes r Resp)
		useR(r)
		_ = r.peek()
	end 'go2'
end 'Kb'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let k = spawn Kb.create(0)
	try k.go1(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
error E3102: <fragment>:43:11: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-sm-behaviour-use-then-peek -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `sm-behaviour-use-then-peek` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eatM(consumes r Resp)
		r.fin(1)
	end 'eatM'

	export function go(consumes r Resp)
		self.eatM(r)
		r.fin(2)
	end 'go'

	export function go1(consumes r Resp)
		self.eatM(r)
	end 'go1'

	export function go2(consumes r Resp)
		useR(r)
		_ = r.peek()
	end 'go2'
end 'Kb'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let k = spawn Kb.create(0)
	try k.go2(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
error E3102: <fragment>:43:11: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-sm-main-var-iso-fn-result -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `sm-main-var-iso-fn-result` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function mkI3() returns Resp
	return Resp.create(0)
end 'mkI3'

function main() returns ExitCode
	let r = mkI3()
	useR(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-cond-two-fresh -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `cond-two-fresh` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let r = (mkR() if 1 != 0 else mkR())
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-cond-fresh-and-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `cond-fresh-and-var` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	let a = Resp.create(0)
	let r = (a if 1 != 0 else mkR())
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:27:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-cond-union-fresh -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `cond-union-fresh` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let s = (giveS(Resp.create(0)) if 1 != 0 else Sent.ok)
	useS(s)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-cond-in-arg -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `cond-in-arg` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function mkR() returns Resp
	return Resp.create(0)
end 'mkR'

function main() returns ExitCode
	useR((mkR() if 1 != 0 else mkR()))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-inner-block-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-inner-block-shadow` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	if 1 != 0 'i1'
		let r = Resp.create(1)
		r.fin(1)
	end 'i1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-same-scope-rebind -->
<!-- skip: language difference: a name is bound once in a scope, so a second let of a name is E3006, where maxon allows it and refuses it only while the first holds a live linear value (E3223) (README, Where it differs from Maxon: A name is bound once in a scope) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sh-same-scope-rebind` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	let r = Resp.create(1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:25:2: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sh-match-payload-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-match-payload-shadow` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(0)
	match consumes giveS(Resp.create(1)) 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-match-payload-shadow-outer-moved-inside -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sh-match-payload-shadow-outer-moved-inside` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(0)
	match giveS(Resp.create(1)) 'x1'
		ok then r.fin(5)
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sh-handler-name-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-handler-name-shadow` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq2'

function main() returns ExitCode
	let a = spawn Hq2.create(0)
	let r = Resp.create(0)
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-handler-name-shadow-live-outer-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sh-handler-name-shadow-live-outer-dropped` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq2'

function main() returns ExitCode
	let a = spawn Hq2.create(0)
	let r = Resp.create(0)
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:42:2: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sh-loop-body-continue -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sh-loop-body-continue` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		i = lg(0)
		if i != 0 'i2'
			continue
		end 'i2'
		r.fin(1)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:4: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sh-loop-body-fresh-each-iter -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-loop-body-fresh-each-iter` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 3 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		r.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-param-shadow-let -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `sh-param-shadow-let` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f(r Resp)
	let r = Resp.create(1)
	r.fin(1)
end 'f'

function main() returns ExitCode
	f(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:21:10: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-sh-param-shadow-inner -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-param-shadow-inner` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f(consumes r Resp)
	if 1 != 0 'i1'
		let r = Resp.create(1)
		r.fin(1)
	end 'i1'
	r.fin(2)
end 'f'

function main() returns ExitCode
	f(Resp.create(0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-var-assign-inner-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh-var-assign-inner-shadow` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	var r = Resp.create(0)
	if 1 != 0 'i1'
		var r = Resp.create(1)
		r.fin(1)
		r = Resp.create(2)
		r.fin(2)
	end 'i1'
	r.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-un-two-linear-payloads-one-consumed -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `un-two-linear-payloads-one-consumed` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Pair
	none
	both(a Resp, b Resp)
end 'Pair'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function usePair(p Pair)
	match p 'x1'
		none then break
		both(x, _) then x.fin(1)
	end 'x1'
end 'usePair'

function main() returns ExitCode
	usePair(Pair.both(Resp.create(0), b: Resp.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:29:3: the case 'both' carries the linear value 'b', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-un-mixed-payloads -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `un-mixed-payloads` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Mx
	none
	m(n Num, r Resp)
end 'Mx'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useMx(consumes p Mx)
	match consumes p 'x1'
		none then break
		m(k, x) then x.fin(k)
	end 'x1'
end 'useMx'

function main() returns ExitCode
	useMx(Mx.m(1, r: Resp.create(0)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-un-nested-wrap -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `un-nested-wrap` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Outer
	o(s Sent)
	n
end 'Outer'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS2(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS2'

function useO(consumes p Outer)
	match consumes p 'x1'
		n then break
		o(s) then useS2(s)
	end 'x1'
end 'useO'

function main() returns ExitCode
	useO(Outer.o(giveS(Resp.create(0))))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-un-nested-wrap-arm-ignores -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `un-nested-wrap-arm-ignores` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Outer
	o(s Sent)
	n
end 'Outer'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useO(p Outer)
	match p 'x1'
		n then break
		o then break
	end 'x1'
end 'useO'

function main() returns ExitCode
	useO(Outer.o(giveS(Resp.create(0))))
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:38:3: the case 'o' carries the linear value 's', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ac-un-match-twice-same-var -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `un-match-twice-same-var` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	match consumes s 'x2'
		ok then break
		notSent(r) then r.fin(1)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:8: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-union-literal-iso -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ul-union-literal-iso` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let s = Sent.notSent(r)
	r.fin(1)
	useS(s)
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:35:23: cannot store an isolated 'Resp' into 'Sent.notSent.r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-ul-union-literal-iso-return -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ul-union-literal-iso-return` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function f() returns Sent
	let r = Resp.create(0) as Resp
	let s = Sent.notSent(r)
	r.fin(1)
	return s
end 'f'

function main() returns ExitCode
	useS(f())
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:35:23: cannot store an isolated 'Resp' into 'Sent.notSent.r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-ul-union-literal-iso-dropped-s -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ul-union-literal-iso-dropped-s` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	_ = Sent.notSent(r)
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:28:23: cannot store an isolated 'Resp' into 'Sent.notSent.r', which holds a mutable 'Resp'; `merge` it first
```

<!-- test: model-hand-ac-ul-union-literal-plain -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-union-literal-plain` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let s = Sent.notSent(r)
	r.fin(1)
	useS(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-let-copy -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-let-copy` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let q = r
	r.fin(1)
	q.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-return-then-use -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-return-then-use` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f() returns Resp
	let r = Resp.create(0) as Resp
	r.fin(1)
	return r
end 'f'

function main() returns ExitCode
	let q = f()
	q.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:9: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-iso-param-conversion -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-iso-param-conversion` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function useRI2(consumes r Resp)
	r.fin(1)
end 'useRI2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useRI2(r)
	useR(r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:7: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-plain-then-iso-param -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-plain-then-iso-param` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function useRI2(consumes r Resp)
	r.fin(1)
end 'useRI2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useR(r)
	useRI2(r)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:9: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-peek-in-fn-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-peek-in-fn-after` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	useR(r)
	let z = r.peek()
	r.fin(z)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-handback-after-lend -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-handback-after-lend` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq3'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let a = spawn Hq3.create(0)
	let r = Resp.create(0) as Resp
	useR(r)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:13: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-then-return -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-then-return` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function f() returns Resp
	let r = Resp.create(0) as Resp
	useR(r)
	return r
end 'f'

function main() returns ExitCode
	let q = f()
	q.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:9: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-lend-in-while-cond -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ul-iso-lend-in-while-cond` of redteamAC.hand_ac7, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function consuming(consumes r Resp) returns Num
	r.fin(1)
	return 0
end 'consuming'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	while consuming(r) != 0 'w1'
		let ignored1 = 0 as Num
	end 'w1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:18: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-gh-loopbrk-then-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `gh-loopbrk-then-drop` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function loopbrk()
	let i = 1 as Num
	while i != 0 'w1'
		break
	end 'w1'
end 'loopbrk'

function main() returns ExitCode
	_ = Resp.create(0)
	loopbrk()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-gh-loopbrk-then-consume -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `gh-loopbrk-then-consume` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function loopbrk()
	let i = 1 as Num
	while i != 0 'w1'
		break
	end 'w1'
end 'loopbrk'

function main() returns ExitCode
	let r = Resp.create(0)
	loopbrk()
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-rec-mutual-plain -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-mutual-plain` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function f1(r Resp, c Num)
	if c != 0 'i1'
		g1(r, c: 0)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'f1'

function g1(r Resp, c Num)
	f1(r, c: c)
end 'g1'

function main() returns ExitCode
	let r = Resp.create(0)
	f1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-rec-self-plain -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-self-plain` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function h1(consumes r Resp, c Num)
	if c != 0 'i1'
		h1(r, c: 0)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'h1'

function main() returns ExitCode
	let r = Resp.create(0)
	h1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-rec-self-iso -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-self-iso` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function h1(consumes r Resp, c Num)
	if c != 0 'i1'
		h1(r, c: 0)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'h1'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	h1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-rec-chain-plain -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-chain-plain` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function k1(consumes r Resp, c Num)
	if c != 0 'i1'
		k2(r, c: 0)
	end 'i1' else 'e2'
		k2(r, c: 1)
	end 'e2'
end 'k1'

function k2(consumes r Resp, c Num)
	if c != 0 'i1'
		r.fin(1)
	end 'i1' else 'e2'
		r.fin(2)
	end 'e2'
end 'k2'

function main() returns ExitCode
	let r = Resp.create(0)
	k1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-rec-chain-iso -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-chain-iso` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function k1(consumes r Resp, c Num)
	if c != 0 'i1'
		k2(r, c: 0)
	end 'i1' else 'e2'
		k2(r, c: 1)
	end 'e2'
end 'k1'

function k2(consumes r Resp, c Num)
	if c != 0 'i1'
		r.fin(1)
	end 'i1' else 'e2'
		r.fin(2)
	end 'e2'
end 'k2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	k1(r, c: 1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-rec-forward-ref -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `rec-forward-ref` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function early(consumes r Resp)
	late(r)
	r.fin(1)
end 'early'

function late(consumes r Resp)
	r.fin(1)
end 'late'

function main() returns ExitCode
	early(Resp.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-lp-break-skips-refill -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `lp-break-skips-refill` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		if lg(1) != 0 'i2'
			break
		end 'i2'
		r = Resp.create(2)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:28:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-lp-continue-skips-refill -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `lp-continue-skips-refill` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		i = lg(0)
		if lg(1) != 0 'i2'
			r = Resp.create(2)
			continue
		end 'i2'
		r = Resp.create(3)
	end 'w1'
	r.fin(9)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-lp-zero-iter-for -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `lp-zero-iter-for` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let a = NumArray.create(0)
	let r = Resp.create(0)
	for _ in a 'f1'
		r.fin(1)
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-lp-while-false-consumes -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `lp-while-false-consumes` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	while 0 != 0 'w1'
		r.fin(1)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-lp-while-true-consumes-break -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `lp-while-true-consumes-break` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	while 1 != 0 'w1'
		r.fin(1)
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:23:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ac-lp-while-true-consume-after -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `lp-while-true-consume-after` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(0)
	while 1 != 0 'w1'
		r.fin(1)
		break
	end 'w1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:27:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-lp-loop-condition-consumes-fresh -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `lp-loop-condition-consumes-fresh` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function ckr(consumes r Resp) returns Num
	r.fin(1)
	return 0
end 'ckr'

function main() returns ExitCode
	var i = 1 as Num
	while ckr(Resp.create(0)) != 0 'w1'
		i = 0
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hq-fin-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hq-fin-only` of redteamAC.hand_ac9, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq4
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq4'

function main() returns ExitCode
	let a = spawn Hq4.create(0)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then q.fin(1)
		end 'x6'
	end 'h5'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hq-use-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hq-use-only` of redteamAC.hand_ac9, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq4
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq4'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let a = spawn Hq4.create(0)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then useR(q)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then useR(q)
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then useR(q)
		end 'x6'
	end 'h5'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hq-union-sent -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hq-union-sent` of redteamAC.hand_ac9, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hu
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hu'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let a = spawn Hu.create(0)
	try a.takeS(giveS(Resp.create(0))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then useS(q)
		end 'x2'
	end 'h1'
	try a.takeS(giveS(Resp.create(1))) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then useS(q)
		end 'x4'
	end 'h3'
	try a.takeS(giveS(Resp.create(2))) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then useS(q)
		end 'x6'
	end 'h5'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-wrap-main -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-wrap-main` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Wrap
	w0
	w1(s Sent)
end 'Wrap'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function mkW() returns Wrap
	return Wrap.w1(Sent.notSent(Resp.create(0)))
end 'mkW'

function useW(consumes w Wrap)
	match consumes w 'x1'
		w0 then break
		w1(s) then useS(s)
	end 'x1'
end 'useW'

function main() returns ExitCode
	let w = mkW()
	useW(w)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-wrap-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `n-wrap-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Wrap
	w0
	w1(s Sent)
end 'Wrap'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function mkW() returns Wrap
	return Wrap.w1(Sent.notSent(Resp.create(0)))
end 'mkW'

function main() returns ExitCode
	_ = mkW()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:45:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-n-wrap-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `n-wrap-twice` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Wrap
	w0
	w1(s Sent)
end 'Wrap'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function mkW() returns Wrap
	return Wrap.w1(Sent.notSent(Resp.create(0)))
end 'mkW'

function useW(consumes w Wrap)
	match consumes w 'x1'
		w0 then break
		w1(s) then useS(s)
	end 'x1'
end 'useW'

function main() returns ExitCode
	let w = mkW()
	useW(w)
	useW(w)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:60:7: use of moved value 'w': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-n-wrap-match-leak-payload -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `n-wrap-match-leak-payload` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Wrap
	w0
	w1(s Sent)
end 'Wrap'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function mkW() returns Wrap
	return Wrap.w1(Sent.notSent(Resp.create(0)))
end 'mkW'

function main() returns ExitCode
	let w = mkW()
	match w 'x1'
		w0 then break
		w1 then break
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:47:3: the case 'w1' carries the linear value 's', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-n-wrap-match-s-and-w -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `n-wrap-match-s-and-w` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

union Wrap
	w0
	w1(s Sent)
end 'Wrap'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function mkW() returns Wrap
	return Wrap.w1(Sent.notSent(Resp.create(0)))
end 'mkW'

function useW(consumes w Wrap)
	match consumes w 'x1'
		w0 then break
		w1(s) then useS(s)
	end 'x1'
end 'useW'

function main() returns ExitCode
	let w = mkW()
	match consumes w 'x1'
		w0 then break
		w1(s) then useS(s)
	end 'x1'
	useW(w)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:63:7: use of moved value 'w': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-n-two-pair -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `n-two-pair` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Two
	none
	pair(a Resp, b Resp)
end 'Two'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let t = Two.pair(Resp.create(0), b: Resp.create(1))
	match t 'x1'
		none then break
		pair(a, _) then a.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:38:3: the case 'pair' carries the linear value 'b', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-c-break-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-break-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		if lg(1) != 0 'i2'
			break
		end 'i2'
		r.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:4: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-continue-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-continue-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		i = lg(0)
		if lg(1) != 0 'i2'
			continue
		end 'i2'
		r.fin(1)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:35:4: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-return-in-loop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-return-in-loop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function f()
	let r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		if lg(1) != 0 'i2'
			return
		end 'i2'
		i = lg(0)
	end 'w1'
	r.fin(1)
end 'f'

function main() returns ExitCode
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:4: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-loop-create-consume -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-loop-create-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let r = Resp.create(0)
		r.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-c-loop-consume-outer -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-loop-consume-outer` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-c-loop-consume-and-refill -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-loop-consume-and-refill` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		r = Resp.create(2)
		i = lg(0)
	end 'w1'
	r.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-c-loop-refill-break-before -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-loop-refill-break-before` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		if lg(1) != 0 'i2'
			break
		end 'i2'
		r = Resp.create(2)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:32:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-loop-refill-break-after-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-loop-refill-break-after-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		r.fin(1)
		if lg(1) != 0 'i2'
			break
		end 'i2'
		r = Resp.create(2)
		i = lg(0)
	end 'w1'
	r.fin(5)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-c-loop-refill-cond -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-loop-refill-cond` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin(1)
	if lg(1) != 0 'i1'
		r = Resp.create(2)
	end 'i1'
	r.fin(3)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:35:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-c-if-else-consume -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-if-else-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
	end 'i1' else 'e2'
		r.fin(2)
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-c-if-one-arm -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-if-one-arm` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-nested-if -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `c-nested-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		if lg(2) != 0 'i2'
			r.fin(1)
		end 'i2' else 'e3'
			r.fin(2)
		end 'e3'
	end 'i1' else 'e4'
		if lg(3) != 0 'i5'
			r.fin(3)
		end 'i5'
	end 'e4'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:38:3: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-c-while-cond-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-while-cond-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function fin2(r Resp) returns Num
	r.fin(1)
	return 0
end 'fin2'

function main() returns ExitCode
	let r = Resp.create(0)
	while fin2(r) != 0 'w1'
		let ignored1 = 0 as Num
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:13: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-c-while-cond-consume-once -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-while-cond-consume-once` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function fin2(r Resp) returns Num
	r.fin(1)
	return 1
end 'fin2'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 2 as Num
	while fin2(r) != 0 'w1'
		i = lg(0)
		if lg(i) == 0 'i2'
			break
		end 'i2'
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:13: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-c-if-cond-consume -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `c-if-cond-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function fin2(r Resp) returns Num
	r.fin(1)
	return 1
end 'fin2'

function main() returns ExitCode
	let r = Resp.create(0)
	if fin2(r) != 0 'i1'
		r.fin(1)
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:3: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-s-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-shadow` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		let r = Resp.create(1)
		r.fin(1)
	end 'i1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-s-shadow-drop-inner -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-shadow-drop-inner` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		_ = Resp.create(1)
	end 'i1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:33:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-s-overwrite -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-overwrite` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	r = Resp.create(1)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-s-overwrite-moved -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-overwrite-moved` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	r.fin(1)
	r = Resp.create(1)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-s-overwrite-in-if -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s-overwrite-in-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0)
	if lg(1) != 0 'i1'
		r.fin(1)
	end 'i1'
	r = Resp.create(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-s-overwrite-with-self-call -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-overwrite-with-self-call` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function nxt(consumes r Resp) returns Resp
	r.fin(1)
	return Resp.create(2)
end 'nxt'

function main() returns ExitCode
	var r = Resp.create(0)
	r = nxt(r)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-s-overwrite-with-keep -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-overwrite-with-keep` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function keepR(consumes r Resp) returns Resp
	return r
end 'keepR'

function main() returns ExitCode
	var r = Resp.create(0)
	r = keepR(r)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-s-let-from-var -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-let-from-var` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = r
	a.fin(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-s-alias-in-if -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-alias-in-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	if lg(1) != 0 'i1'
		let a = r
		a.fin(1)
	end 'i1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:35:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-s-alias-in-loop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `s-alias-in-loop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		let a = r
		a.fin(1)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:11: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-s-assign-alias -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `s-assign-alias` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0)
	var a = Resp.create(1)
	a = r
	a.fin(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-w-one-call-open-consume -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `w-one-call-open-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	r.fin(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-w-one-stmt-read -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w-one-stmt-read` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	let z = r.code
	r.fin(z)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-w-one-stmt-bump -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w-one-stmt-bump` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0) as Resp
	r.bump()
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-w-one-stmt-assign -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w-one-stmt-assign` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Resp.create(0) as Resp
	r.code = 5
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-o-cond-new -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-cond-new` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump(mutates self)
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = (Resp.create(0) if lg(1) != 0 else Resp.create(1))
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-o-cond-new-drop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `o-cond-new-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = (Resp.create(0) if lg(1) != 0 else Resp.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:2: this drops '_', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-o-cond-var-fresh -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `o-cond-var-fresh` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = Resp.create(0)
	let r = (a if lg(1) != 0 else Resp.create(1))
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:31:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-o-iter-array -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `o-iter-array` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias SentArray = Array with Sent

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function bump()
		self.code = lg(1)
	end 'bump'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let xs = SentArray.create(0)
	xs.push(giveS(Resp.create(0)))
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:3:11: 'Sent' is a linear value and cannot be a type argument of 'Array': a linear value lives only in locals, parameters and message arguments, so no container, promise, generic record or generic function holds one
```

<!-- test: model-hand-ad-o-record-method-returns-self -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SELF`; the compiler refuses it with E3224. Model program `o-record-method-returns-self` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function me() returns Rs
		return self
	end 'me'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	let a = r.me()
	a.fin()
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:12:10: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ad-o-record-method-passes-self -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SELF`; the compiler refuses it with E3224. Model program `o-record-method-passes-self` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function go()
		eatRs(self)
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function eatRs(x Rs)
	x.fin()
end 'eatRs'

function main() returns ExitCode
	let r = Rs.create(0)
	r.go()
	r.fin()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:12:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ad-o-consuming-method-passes-self-twice -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-passes-self-twice` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function go(consumes self)
		eatRs(self)
		eatRs(self)
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function eatRs(x Rs)
	x.fin()
end 'eatRs'

function main() returns ExitCode
	let r = Rs.create(0)
	r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:9: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-o-consuming-method-keeps-self-out -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-consuming-method-keeps-self-out` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function go(consumes self) returns Rs
		return self
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	let a = r.go()
	a.fin()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-o-consuming-method-self-in-union -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-consuming-method-self-in-union` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Us
	u0
	u1(r Rs)
end 'Us'

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function go(consumes self) returns Us
		return Us.u1(self)
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	let a = r.go()
	match consumes a 'x1'
		u0 then break
		u1(x) then x.fin()
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-o-consuming-method-self-destruct-after-pass -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-self-destruct-after-pass` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function go(destructs self)
		eatRs(self)
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

function eatRs(x Rs)
	x.fin()
end 'eatRs'

function main() returns ExitCode
	let r = Rs.create(0)
	r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:12: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-o-consuming-method-while -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-while` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function go(destructs self)
		var i = 2 as Num
		while i != 0 'w1'
			i = lg(0)
		end 'w1'
	end 'go'
end 'Rs'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rs.create(0)
	r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:13: use of moved value 'self': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-o-consuming-method-field-write-after -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-field-write-after` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function go(destructs self)
		self.n = 3
	end 'go'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:3: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-o-consuming-method-read-after-destruct -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-read-after-destruct` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function go(destructs self) returns Num
		return self.n
	end 'go'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	_ = r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:10: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-o-consuming-method-peek-after-destruct -->
<!-- skip: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-consuming-method-peek-after-destruct` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function pk() returns Num
		return self.n
	end 'pk'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (README, Where it differs from Maxon: A destructor ends its receiver when it returns)
	function go(destructs self) returns Num
		return self.pk()
	end 'go'
end 'Rs'

function main() returns ExitCode
	let r = Rs.create(0)
	_ = r.go()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:10: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-n-handler-shadows-outer -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `n-handler-shadows-outer` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(r Resp)
		r.fin(1)
	end 'take'

	export function two(r Resp, s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = spawn Hq.create(0)
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(r) then r.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:74:2: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-n-handler-shadows-outer-fin -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-handler-shadows-outer-fin` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = spawn Hq.create(0)
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-handler-name-is-sent-var -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-handler-name-is-sent-var` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = spawn Hq.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-handler-name-is-sent-var-use-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `n-handler-name-is-sent-var-use-after` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = spawn Hq.create(0)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:68:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-n-handler-name-int-mixed -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-handler-name-int-mixed` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let r = Resp.create(0)
	let a = spawn Hq.create(0)
	try a.mix(1, r: r, y: 2) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(_, q, _) then q.fin(1)
		end 'x2'
	end 'h1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-arm-name-is-scrutinee -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-arm-name-is-scrutinee` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		ok then break
		notSent(s) then s.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-arm-name-is-scrutinee-after -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `n-arm-name-is-scrutinee-after` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		ok then break
		notSent(s) then s.fin(1)
	end 'x1'
	useS(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:43:7: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-n-arm-name-is-outer-linear -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `n-arm-name-is-outer-linear` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(consumes r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(7)
	let s = giveS(Resp.create(0))
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
	r.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-arm-name-is-outer-linear-drop -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `n-arm-name-is-outer-linear-drop` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(7)
	let s = giveS(Resp.create(0))
	match s 'x1'
		ok then break
		notSent then break
	end 'x1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:35:3: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-n-arm-name-is-outer-linear-use-outer -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `n-arm-name-is-outer-linear-use-outer` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	let r = Resp.create(7)
	let s = giveS(Resp.create(0))
	match s 'x1'
		ok then r.fin(1)
		notSent(r) then r.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:33:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ad-j-break-in-arm -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `j-break-in-arm` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function main() returns ExitCode
	var i = 2 as Num
	while i != 0 'w1'
		let s = giveS(Resp.create(0))
		match s 'x2'
			ok then break
			notSent then break 'w1'
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:40:4: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-j-return-in-arm -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `j-return-in-arm` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function giveS(r Resp) returns Sent
	return Sent.notSent(r)
end 'giveS'

function f()
	let s = giveS(Resp.create(0))
	match s 'x1'
		ok then break
		notSent then return
	end 'x1'
end 'f'

function main() returns ExitCode
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:34:3: the case 'notSent' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-j-handler-return -->
<!-- skip: language difference: a mailbox has no capacity, so a spawn names none, no send fails mailboxFull or waits with sendTimeout:, and the runtime slows a sender of a service that is behind instead (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3224. Model program `j-handler-return` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(r Resp)
		r.fin(1)
	end 'take'

	export function two(r Resp, s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function useS(s Sent)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function f(a Hq.handle)
	try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then return
		end 'x2'
	end 'h1'
end 'f'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	f(a)
	f(a)
	f(a)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:62:4: the case 'mailboxFull' carries the linear value 'r', and this arm must bind it to a name and consume it: a pattern that leaves it behind drops it
```

<!-- test: model-hand-ad-j-handler-in-loop-refill -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `j-handler-in-loop-refill` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then q.fin(1)
			end 'x3'
		end 'h2'
		r = Resp.create(1)
		i = lg(0)
	end 'w1'
	r.fin(1)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-j-handler-in-loop-no-refill -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `j-handler-in-loop-no-refill` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let r = Resp.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then q.fin(1)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:68:14: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-j-handler-in-loop-refill-both -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `j-handler-in-loop-refill-both` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sent
	ok
	notSent(r Resp)
end 'Sent'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Hq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Resp)
		r.fin(1)
	end 'take'

	export function two(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'two'

	export function mix(x Num, consumes r Resp, y Num)
		r.fin(x)
	end 'mix'

	export function takeS(consumes s Sent)
		useS(s)
	end 'takeS'
end 'Hq'

function lg(x Num) returns Num
	return x
end 'lg'

function useS(consumes s Sent)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	var r = Resp.create(0)
	var i = 3 as Num
	while i != 0 'w1'
		try a.take(r) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(q) then q.fin(1)
			end 'x3'
		end 'h2'
		r = Resp.create(5)
		i = lg(0)
	end 'w1'
	r.fin(1)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function later1(consumes r Resp)
	r.fin(1)
end 'later1'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	later1(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-chain -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-chain` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function c1(consumes r Resp)
	c2(r)
end 'c1'

function c2(consumes r Resp)
	c3(r)
end 'c2'

function c3(consumes r Resp)
	r.fin(1)
end 'c3'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	c1(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-mutual -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-mutual` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function m1(r Resp, n Num)
	if n != 0 'i1'
		m2(r, n: lg(0))
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'm1'

function m2(r Resp, n Num)
	m1(r, n: n)
end 'm2'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	m1(r, n: 3)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-self -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-self` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function m1(consumes r Resp, n Num)
	if n != 0 'i1'
		m1(r, n: lg(0))
	end 'i1' else 'e2'
		r.fin(1)
	end 'e2'
end 'm1'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	m1(r, n: 3)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-self-no-keep -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `k-forward-keeper-self-no-keep` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function lg(x Num) returns Num
	return x
end 'lg'

function m1(r Resp, n Num)
	if n != 0 'i1'
		m1(r, n: lg(0))
	end 'i1'
end 'm1'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	m1(r, n: 3)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-through-method -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-through-method` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Hd
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	function eat(consumes r Resp)
		r.fin(1)
	end 'eat'

	function eatBoth(consumes r Resp, consumes s Resp)
		r.fin(1)
		s.fin(1)
	end 'eatBoth'
end 'Hd'

function viaH(h Hd, consumes r Resp)
	h.eat(r)
end 'viaH'

function main() returns ExitCode
	let h = Hd.create(0)
	let r = Resp.create(0) as Resp
	viaH(h, r: r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-in-spawn -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-in-spawn` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

service Kf
	var n as Num

	static function create(consumes r Resp) returns Self
		r.fin(1)
		return Self{n: 1}
	end 'create'
end 'Kf'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	_ = spawn Kf.create(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-in-new -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-forward-keeper-in-new` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

type Hh
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Hh'

function useR(consumes r Resp)
	r.fin(1)
end 'useR'

function main() returns ExitCode
	let r = Resp.create(0) as Resp
	_ = Hh.create(0)
	useR(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper-union-fn -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-forward-keeper-union-fn` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Resp)
end 'Sn'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function later2(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'later2'

function main() returns ExitCode
	let s = Sn.notSent(Resp.create(0)) as Sn
	later2(s)
	later2(s)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:9: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-forward-keeper-union-fn-once -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-forward-keeper-union-fn-once` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Resp)
end 'Sn'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function later2(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'later2'

function main() returns ExitCode
	let s = Sn.notSent(Resp.create(0)) as Sn
	later2(s)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper-union-fn-peek -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-forward-keeper-union-fn-peek` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Resp)
end 'Sn'

type Resp
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'
end 'Resp'

function later2(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'later2'

function main() returns ExitCode
	let s = Sn.ok as Sn
	later2(s)
	later2(s)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-hole-match-window -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hole-match-window` of redteamAD.hand_ad9, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ub
	u0
	u1(b Bx)
end 'Ub'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let u = Ub.u1(Bx.create(0)) as Ub
	let v = Rl.create(0) as Rl
	match u 'x1'
		u0 then useS(giveS(v))
		u1 then useS(giveS(v))
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-clean-one-call-open -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `clean-one-call-open` of redteamAD.hand_ad9, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'Rl'

type Bx2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eat(consumes r Rl)
		useS(giveS(r))
	end 'eat'
end 'Bx2'

function giveS(consumes r Rl) returns Sn
	return Sn.notSent(r)
end 'giveS'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function main() returns ExitCode
	let bx = Bx2.create(0) as Bx2
	let v = Rl.create(0) as Rl
	bx.eat(v)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-b1-byref-union-param -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `b1-byref-union-param` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatM(mutates u Sh)
	match u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatM'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	eatM(u)
	match u 'x1'
		none then break
		held(q) then q.fin(2)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:41:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:50:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-af-b2-byref-union-param-once -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `b2-byref-union-param-once` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatM(mutates u Sh)
	match u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatM'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	eatM(u)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:41:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-af-b3-byref-union-param-refilled -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `b3-byref-union-param-refilled` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatM(mutates u Sh)
	match u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatM'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	eatM(u)
	u = Sh.held(Rl.create(2))
	eatM(u)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:41:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-af-r1-record-field-union-match -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `r1-record-field-union-match` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uq
	none
	held(r Rl)

	function peekit() returns Num
		return 1
	end 'peekit'
end 'Uq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Pk
	var u as Uq

	static function create(u Uq) returns Self
		return Self{u: u}
	end 'create'
end 'Pk'

function main() returns ExitCode
	let k = Pk.create(Uq.held(Rl.create(1)))
	match k.u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:43:6: the field 'u' holds a linear value, and a linear value lives only in locals, parameters and message arguments: a field would keep it past the code that must consume it
error E3224: <fragment>:53:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-af-b4-binder-named-like-linear-outer -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b4-binder-named-like-linear-outer` of redteamAF.hand_af15, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let x = Rl.create(9)
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(x) then x.fin(1)
	end 'x1'
	x.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh1-binder-iso-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh1-binder-iso-param` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let q = Rl.create(9) as Rl
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(q) then useI(q)
	end 'x1'
	q.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh4-inner-let-iso-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh4-inner-let-iso-param` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let q = Rl.create(9) as Rl
	if lg(1) != 0 'i1'
		let q = Rl.create(3) as Rl
		useI(q)
	end 'i1'
	q.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh5-inner-let-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh5-inner-let-send` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(consumes r Rl)
		r.fin(1)
	end 'go'
end 'S'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let k = spawn S.create(0)
	let q = Rl.create(9) as Rl
	if lg(1) != 0 'i1'
		let q = Rl.create(3) as Rl
		try k.go(q) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(z) then z.fin(2)
			end 'x3'
		end 'h2'
	end 'i1'
	q.fin(2)
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh6-inner-let-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh6-inner-let-in-loop` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let q = Rl.create(9) as Rl
	var i = 2 as Num
	while i != 0 'w1'
		let q = Rl.create(3) as Rl
		useI(q)
		i = lg(0)
	end 'w1'
	q.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh8-binder-iso-bx -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh8-binder-iso-bx` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Bx)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let y = Bx.create(9) as Bx
	let m = Mq.m1(Bx.create(1))
	match consumes m 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeB(y.clone())
	end 'x1'
	takeB(y)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh12-param-shadow -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh12-param-shadow` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Bx)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes y Bx, consumes m Mq)
	match consumes m 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeB(y.clone())
	end 'x1'
	takeB(y)
end 'f'

function main() returns ExitCode
	f(Bx.create(1), m: Mq.m1(Bx.create(2)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh14-loop-reuse -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh14-loop-reuse` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Bx)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let y = Bx.create(9) as Bx
	var i = 2 as Num
	while i != 0 'w1'
		let m = Mq.m1(Bx.create(1))
		match consumes m 'x2'
			m0(x) then x.fin(1)
			m1(y) then takeB(y.clone())
		end 'x2'
		i = lg(0)
	end 'w1'
	takeB(y)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-c4-clone-mixed-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `c4-clone-mixed-union` of redteamAF.hand_af21, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let u = Mp.m1(Bx.create(1))
	let v = u.clone()
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
	match v 'x2'
		m0(x) then x.fin(2)
		m1(y) then y.n = 2
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:49:10: 'Mp' is unique (its field 'x' holds a unique 'Rl') and cannot be cloned
```

<!-- test: model-hand-af-l1-continue-after-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l1-continue-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	var i = 2 as Num
	while i != 0 'w1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		i = lg(0)
		continue
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:47:9: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-af-l2-conditional-continue-after-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l2-conditional-continue-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let i = 2 as Num
	while i != 0 'w1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		if lg(1) != 0 'i3'
			continue
		end 'i3'
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:47:9: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-af-l3-break-after-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `l3-break-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let i = 2 as Num
	while i != 0 'w1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:42:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-l4-continue-before-consume -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `l4-continue-before-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let i = 2 as Num
	while i != 0 'w1'
		if lg(0) != 0 'i2'
			continue
		end 'i2'
		match u 'x3'
			none then break
			held(q) then q.fin(1)
		end 'x3'
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:46:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-l5-continue-skips-consume-then-consume-after-loop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l5-continue-skips-consume-then-consume-after-loop` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	var i = 2 as Num
	while i != 0 'w1'
		if lg(1) != 0 'i2'
			i = lg(0)
			continue
		end 'i2'
		match u 'x3'
			none then break
			held(q) then q.fin(1)
		end 'x3'
		break
	end 'w1'
	match u 'x4'
		none then break
		held(q) then q.fin(1)
	end 'x4'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:57:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-af-l6-refill-before-continue -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `l6-refill-before-continue` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	var i = 2 as Num
	while i != 0 'w1'
		match consumes u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		u = Sh.held(Rl.create(2))
		i = lg(0)
		continue
	end 'w1'
	match consumes u 'x3'
		none then break
		held(q) then q.fin(1)
	end 'x3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-l7-refill-only-on-one-path -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `l7-refill-only-on-one-path` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	let i = 2 as Num
	while i != 0 'w1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		if lg(1) != 0 'i3'
			u = Sh.held(Rl.create(2))
			continue
		end 'i3'
		break
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:46:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-l8-refill-only-on-one-path-then-use -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l8-refill-only-on-one-path-then-use` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	let i = 2 as Num
	while i != 0 'w1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		if lg(1) != 0 'i3'
			u = Sh.held(Rl.create(2))
			continue
		end 'i3'
		break
	end 'w1'
	match u 'x4'
		none then break
		held(q) then q.fin(1)
	end 'x4'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:57:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-af-l11-for-break -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `l11-for-break` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let xs = NumArray.create(0)
	xs.push(1)
	xs.push(2)
	for _ in xs 'f1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		break
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:45:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-l12-for-continue-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l12-for-continue-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	let xs = NumArray.create(0)
	xs.push(1)
	xs.push(2)
	for _ in xs 'f1'
		match u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
		continue
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:9: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-af-s1-binder-named-like-outer-iso -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s1-binder-named-like-outer-iso` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let q = Rl.create(9) as Rl
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	q.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s2-binder-named-like-outer-plain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s2-binder-named-like-outer-plain` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let q = Rl.create(9)
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	q.fin(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s3-binder-named-like-scrutinee -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s3-binder-named-like-scrutinee` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(u) then u.fin(1)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s6-binder-two-arms-same-name -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s6-binder-two-arms-same-name` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let u = Mx.m1(Bx.create(1))
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1(x) then takeB(x.clone())
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s7-binder-reuse-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s7-binder-reuse-after` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	let q = Rl.create(2)
	q.fin(3)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s8-binder-shadows-param -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `s8-binder-shadows-param` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function f(consumes q Rl, u Sh)
	match u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Rl.create(5), u: Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:39:10: this drops 'q', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-s9-binder-shadows-iso-param-kept -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s9-binder-shadows-iso-param-kept` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function f(consumes q Rl, consumes u Sh)
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	q.fin(2)
end 'f'

function main() returns ExitCode
	f(Rl.create(5), u: Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s14-binder-shadows-then-moved-away -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s14-binder-shadows-then-moved-away` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	var q = Rl.create(9) as Rl
	useI(q)
	let u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	q = Rl.create(3)
	q.fin(4)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-s15-plain-payload-binder-shadow -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s15-plain-payload-binder-shadow` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let y = Bx.create(5)
	let u = Mp.m1(Bx.create(1))
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	y.n = 3
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-p1-plain-mixed-in-fn -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p1-plain-mixed-in-fn` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(u Mp)
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let u = Mp.m1(Bx.create(1))
	eatMp(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-p4-plain-mixed-share-payload -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-plain-mixed-share-payload` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let b = Bx.create(1)
	let u = Mp.m1(b)
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	b.n = 3
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p6-plain-mixed-readonly-payload-in-union-from-param` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function buildw(b Bx) returns Mp
	return Mp.m1(b)
end 'buildw'

function main() returns ExitCode
	let b = Bx.create(1)
	match buildw(b) 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-p7-plain-mixed-frozen-payload -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `p7-plain-mixed-frozen-payload` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let b = freeze(Bx.create(1))
	let u = Mp.m1(b)
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:49:16: cannot store an immutable 'Bx' into 'Mp.m1.y', which holds a mutable 'Bx'; declare the payload `immutable Bx`
```

<!-- test: model-hand-af-p8-plain-mixed-immutable-payload-field -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-WRITE`; the compiler refuses it with E3197. Model program `p8-plain-mixed-immutable-payload-field` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Bx)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let u = Mq.m1(freeze(Bx.create(1)))
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:51:14: cannot write 'n' through 'y', which is immutable
```

<!-- test: model-hand-af-w4-method-on-outer-record -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w4-method-on-outer-record` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Own
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eatI(consumes r Rl)
		r.fin(1)
	end 'eatI'

	function eatU(consumes u Sh)
		match consumes u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'eatU'
end 'Own'

function main() returns ExitCode
	let o = Own.create(0)
	match consumes Sh.held(Rl.create(1)) 'x1'
		none then break
		held(q) then o.eatI(q)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-w5-union-to-record-method -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w5-union-to-record-method` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Own
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function eatI(consumes r Rl)
		r.fin(1)
	end 'eatI'

	function eatU(consumes u Sh)
		match consumes u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'eatU'
end 'Own'

function main() returns ExitCode
	let o = Own.create(0)
	o.eatU(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-w10-two-cases-two-sinks -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `w10-two-cases-two-sinks` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let m = Mx.m1(Bx.create(1))
	match m 'x1'
		m0(x) then useI(x)
		m1(y) then takeB(y)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:58:19: 'x' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-af-w11-mixed-nonlinear-moved-to-send -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w11-mixed-nonlinear-moved-to-send` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Bk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeB(consumes b Bx)
		b.n = 1
	end 'takeB'
end 'Bk'

function main() returns ExitCode
	let k = spawn Bk.create(0)
	let m = Mx.m1(Bx.create(1))
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then try k.takeB(y) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-w12-early-return-in-arm -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w12-early-return-in-arm` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function first(consumes u Sh, c Num)
	match consumes u 'x1'
		none then return
		held(q) then q.fin(c)
	end 'x1'
end 'first'

function main() returns ExitCode
	first(Sh.held(Rl.create(1)), c: 2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-w13-union-built-in-branch -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w13-union-built-in-branch` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = Sh.none
	if lg(1) != 0 'i1'
		u = Sh.held(Rl.create(1))
	end 'i1' else 'e2'
		u = Sh.held(Rl.create(2))
	end 'e2'
	match u 'x3'
		none then break
		held(q) then q.fin(1)
	end 'x3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-w14-match-then-rebuild-same-var -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `w14-match-then-rebuild-same-var` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function giveH(consumes r Rl) returns Sh
	return Sh.held(r)
end 'giveH'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	match u 'x1'
		none then break
		held(q) then u = giveH(q)
	end 'x1'
	match u 'x2'
		none then break
		held(q) then q.fin(1)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:49:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-af-m1-param-union-match-fin -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `m1-param-union-match-fin` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(u Sh)
		match u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'eat'
end 'Kx'

function main() returns ExitCode
	let a = spawn Kx.create(0)
	try a.eat(Sh.held(Rl.create(1))) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:56:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-m5-param-union-two-matches-in-two-behaviours -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `m5-param-union-two-matches-in-two-behaviours` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function a(u Sh)
		match u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'a'

	export function b(u Sh)
		match u 'x1'
			none then break
			held(q) then q.fin(2)
		end 'x1'
	end 'b'
end 'Kx'

function main() returns ExitCode
	let a = spawn Kx.create(0)
	try a.a(Sh.held(Rl.create(1))) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:63:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-m7-param-union-in-function -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m7-param-union-in-function` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eat(consumes u Sh)
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eat'

function main() returns ExitCode
	eat(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-m8-param-union-in-function-in-behaviour -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m8-param-union-in-function-in-behaviour` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go()
		eat(Sh.held(Rl.create(1)))
	end 'go'
end 'Kx'

function eat(consumes u Sh)
	match consumes u 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eat'

function main() returns ExitCode
	let a = spawn Kx.create(0)
	try a.go() otherwise ignore
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-m9-behaviour-local-union -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m9-behaviour-local-union` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go()
		let u = Sh.held(Rl.create(1))
		match consumes u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'go'
end 'Kx'

function main() returns ExitCode
	let a = spawn Kx.create(0)
	try a.go() otherwise ignore
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-m10-behaviour-param-union-iso-fn -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `m10-behaviour-param-union-iso-fn` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(u Sh)
		match u 'x1'
			none then break
			held(q) then useI(q)
		end 'x1'
	end 'eat'
end 'Kx'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let a = spawn Kx.create(0)
	try a.eat(Sh.held(Rl.create(1))) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:60:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-m12-behaviour-param-mixed-store-assign -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `m12-behaviour-param-mixed-store-assign` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kx
	var n as Num
	var b as Bx

	static function create(n Num, consumes b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'

	export function eat(u Mx)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.b = y
		end 'x1'
	end 'eat'
end 'Kx'

function main() returns ExitCode
	let a = spawn Kx.create(0, b: Bx.create(0))
	try a.eat(Mx.m1(Bx.create(1))) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:65:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-af-m13-behaviour-param-plain-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `m13-behaviour-param-plain-store` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kx
	var n as Num
	var b as Bx

	static function create(n Num, consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, b: merge b}
	end 'create'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.b = y
		end 'x1'
	end 'eat'
end 'Kx'

function main() returns ExitCode
	let a = spawn Kx.create(0, b: Bx.create(0))
	try a.eat(Mp.m1(Bx.create(1))) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:65:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-t8-wo-payload -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `t8-wo-payload` of redteamAG.hand_ag1, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	let u = Mq.m1(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 4
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-bm-nowin-keep-p -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3201. Model program `bm-nowin-keep-p` of redteamAG.hand_ag12, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Wo
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Wo, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function putKeep(b Bx)
		self.item.keep = b
	end 'putKeep'

	export function eat(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.item.keep = y.p
		end 'x1'
	end 'eat'
end 'Bm'

function eatMr(pV Mr)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.q.n = 1
	end 'x1'
end 'eatMr'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Wo.create(Bx.create(0), item: Bx.create(1)), plain: Bx.create(2), hq: Hq.create(Bx.create(3), q: Bx.create(4)))
	try k.eat(Mr.m1(Hq.create(Bx.create(1), q: Bx.create(2)))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMr(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3201: <fragment>:76:20: 'b' is mutable outside 'self.item'; a store into an isolated region takes values, immutable or isolated
error E3201: <fragment>:82:32: 'y.p' is mutable outside 'self.item'; a store into an isolated region takes values, immutable or isolated
```

<!-- test: model-hand-ag-bm-nowin-plain -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3201. Model program `bm-nowin-plain` of redteamAG.hand_ag12, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Wo
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Wo, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function putKeep(b Bx)
		self.item.keep = b
	end 'putKeep'

	export function eat(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.plain = y.p
		end 'x1'
	end 'eat'
end 'Bm'

function eatMr(pV Mr)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.q.n = 1
	end 'x1'
end 'eatMr'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Wo.create(Bx.create(0), item: Bx.create(1)), plain: Bx.create(2), hq: Hq.create(Bx.create(3), q: Bx.create(4)))
	try k.eat(Mr.m1(Hq.create(Bx.create(1), q: Bx.create(2)))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMr(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3201: <fragment>:76:20: 'b' is mutable outside 'self.item'; a store into an isolated region takes values, immutable or isolated
```

<!-- test: model-hand-ag-bm-nowin-hq -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3201. Model program `bm-nowin-hq` of redteamAG.hand_ag12, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Wo
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Wo, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function putKeep(b Bx)
		self.item.keep = b
	end 'putKeep'

	export function eat(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.hq = y
		end 'x1'
	end 'eat'
end 'Bm'

function eatMr(pV Mr)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.q.n = 1
	end 'x1'
end 'eatMr'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Wo.create(Bx.create(0), item: Bx.create(1)), plain: Bx.create(2), hq: Hq.create(Bx.create(3), q: Bx.create(4)))
	try k.eat(Mr.m1(Hq.create(Bx.create(1), q: Bx.create(2)))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMr(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3201: <fragment>:76:20: 'b' is mutable outside 'self.item'; a store into an isolated region takes values, immutable or isolated
```

<!-- test: model-hand-ag-f1-control-no-window -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f1-control-no-window` of redteamAG.hand_ag16, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep.clone(), item: item}
	end 'create'
end 'Wo'

function keepIn(b Bx, mutates w Wo)
	w.keep = b.clone()
end 'keepIn'

function main() returns ExitCode
	var h = Wo.create(Bx.create(0), item: Bx.create(1))
	let u = Mp.m1(Bx.create(1)) as Mp
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1(y) then keepIn(y, w: h)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s1-beh-if-else-match-both -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s1-beh-if-else-match-both` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service K
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(consumes u Sh)
		if lg(1) != 0 'i1'
			match consumes u 'x2'
				none then break
				held(q) then q.fin(1)
			end 'x2'
		end 'i1' else 'e3'
			match consumes u 'x4'
				none then break
				held(q) then q.fin(2)
			end 'x4'
		end 'e3'
	end 'eat'
end 'K'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let k = spawn K.create(0)
	try k.eat(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s2-beh-if-match-else-call -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s2-beh-if-match-else-call` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service K
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(consumes u Sh)
		if lg(1) != 0 'i1'
			match consumes u 'x2'
				none then break
				held(q) then q.fin(1)
			end 'x2'
		end 'i1' else 'e3'
			eatSh(u)
		end 'e3'
	end 'eat'
end 'K'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let k = spawn K.create(0)
	try k.eat(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s3-iso-local-if-else -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s3-iso-local-if-else` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let u = Sh.held(Rl.create(1)) as Sh
	if lg(1) != 0 'i1'
		match consumes u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
	end 'i1' else 'e3'
		eatSh(u)
	end 'e3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s6-w4-none-in-both-then-held -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s6-w4-none-in-both-then-held` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	if lg(1) != 0 'i1'
		u = Sh.held(Rl.create(1))
	end 'i1' else 'e2'
		u = Sh.held(Rl.create(2))
	end 'e2'
	eatSh(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s7-w4-none-loop-fill-consume -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s7-w4-none-loop-fill-consume` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	var i = 2 as Num
	while i != 0 'w1'
		u = Sh.held(Rl.create(1))
		eatSh(u)
		u = Sh.none
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s9-w3-iso-param-two-fns -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s9-w3-iso-param-two-fns` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function f(consumes u Sh)
	if lg(1) != 0 'i1'
		match consumes u 'x2'
			none then break
			held(q) then q.fin(1)
		end 'x2'
	end 'i1' else 'e3'
		eatSh(u)
	end 'e3'
end 'f'

function main() returns ExitCode
	f(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s10-w3-local-from-plain-local -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s10-w3-local-from-plain-local` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	let u = Mq.m1(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 1
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s11-w3-local-inline-new -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s11-w3-local-inline-new` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let u = Mq.m1(Wo.create(Bx.create(0), item: Bx.create(1))) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 1
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s13-w1-match-then-send-state-method -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s13-w1-match-then-send-state-method` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service K
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function put(consumes r Rl)
		r.fin(1)
	end 'put'

	export function eat(consumes u Sh)
		match consumes u 'x1'
			none then break
			held(q) then self.put(q)
		end 'x1'
	end 'eat'
end 'K'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let k = spawn K.create(0)
	try k.eat(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-s14-w2-refill-from-arm-fn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s14-w2-refill-from-arm-fn` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function again(consumes q Rl) returns Sh
	return Sh.held(q)
end 'again'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then u = Sh.none
		held(q) then u = again(q)
	end 'x1'
	eatSh(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-h8-handback-vacant-literal -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h8-handback-vacant-literal` of redteamAG.hand_ag18, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Cap1
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeSh(u Sh)
		match u 'x1'
			none then break
			held(qV) then qV.fin(1)
		end 'x1'
	end 'takeSh'

	export function takeMp(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'takeMp'

	export function takeMx(u Mx)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then takeB(y)
		end 'x1'
	end 'takeMx'

	export function takeMr(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.q.n = 1
		end 'x1'
	end 'takeMr'

	export function poke()
		self.n = 1
	end 'poke'
end 'Cap1'

function takeB(consumes b Bx)
end 'takeB'

function eatSh(pV Sh)
	match pV 'x1'
		none then break
		held(qV) then qV.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let k = spawn Cap1.create(0)
	try k.poke() otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	var v = Sh.none
	try k.takeSh(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then v = z
		end 'x4'
	end 'h3'
	eatSh(v)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-h9-handback-overwrite-vacant -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `h9-handback-overwrite-vacant` of redteamAG.hand_ag18, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Cap1
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeSh(u Sh)
		match u 'x1'
			none then break
			held(qV) then qV.fin(1)
		end 'x1'
	end 'takeSh'

	export function takeMp(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'takeMp'

	export function takeMx(u Mx)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then takeB(y)
		end 'x1'
	end 'takeMx'

	export function takeMr(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.q.n = 1
		end 'x1'
	end 'takeMr'

	export function poke()
		self.n = 1
	end 'poke'
end 'Cap1'

function takeB(consumes b Bx)
end 'takeB'

function eatSh(pV Sh)
	match pV 'x1'
		none then break
		held(qV) then qV.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let k = spawn Cap1.create(0)
	try k.poke() otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	var v = Sh.none
	try k.takeSh(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then v = z
		end 'x4'
	end 'h3'
	v = Sh.none
	eatSh(v)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:137:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-b5-binder-named-like-scrutinee -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `b5-binder-named-like-scrutinee` of redteamAG.hand_ag19, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	match u 'x1'
		none then u = Sh.none
		held(u) then u.fin(1)
	end 'x1'
	match u 'x2'
		none then break
		held(q) then q.fin(2)
	end 'x2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:45:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ag-b6-binder-named-like-scrutinee-refill -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `b6-binder-named-like-scrutinee-refill` of redteamAG.hand_ag19, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	match u 'x1'
		none then u = Sh.none
		held(u) then u.fin(1)
	end 'x1'
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:52:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ag-beh-mp-state-plain -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mp-state-plain` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function keepP(b Bx)
		self.plain = b
	end 'keepP'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.plain = y
		end 'x1'
	end 'eat'
end 'Bm'

function eatMp(pV Mp)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-beh-mp-state-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mp-state-write` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function keepP(b Bx)
		self.plain = b
	end 'keepP'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 3
		end 'x1'
	end 'eat'
end 'Bm'

function eatMp(pV Mp)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-beh-mp-state-method -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mp-state-method` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function keepP(b Bx)
		self.plain = b
	end 'keepP'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keepP(y)
		end 'x1'
	end 'eat'
end 'Bm'

function eatMp(pV Mp)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-beh-mp-state-item -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `beh-mp-state-item` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function keepP(b Bx)
		self.plain = b
	end 'keepP'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.item = y
		end 'x1'
	end 'eat'
end 'Bm'

function eatMp(pV Mp)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:73:27: 'y' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; declare it `as isolated Bx`, or store a copy
```

<!-- test: model-hand-ag-beh-mp-state-none -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mp-state-none` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	function keepP(b Bx)
		self.plain = b
	end 'keepP'

	export function eat(u Mp)
		match u 'x1'
			m0(x) then x.fin(1)
			m1 then break
		end 'x1'
	end 'eat'
end 'Bm'

function eatMp(pV Mp)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-beh-mr-state-hq -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mr-state-hq` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	export function eat(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.hq = y
		end 'x1'
	end 'eat'
end 'Bm'

function eatMr(pV Mr)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.q.n = 1
	end 'x1'
end 'eatMr'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mr.m1(Hq.create(Bx.create(1), q: Bx.create(2)))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMr(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-beh-mr-state-hq-part -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `beh-mr-state-hq-part` of redteamAG.hand_ag2, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

service Bm
	var n as Num
	var item as Bx
	var plain as Bx
	var hq as Hq

	static function create(n Num, consumes item Bx, consumes plain Bx, consumes hq Hq) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, item: item, plain: merge plain, hq: merge hq}
	end 'create'

	export function eat(u Mr)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.plain = y.p
		end 'x1'
	end 'eat'
end 'Bm'

function eatMr(pV Mr)
	match pV 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.q.n = 1
	end 'x1'
end 'eatMr'

function main() returns ExitCode
	let k = spawn Bm.create(0, item: Bx.create(0), plain: Bx.create(1), hq: Hq.create(Bx.create(1), q: Bx.create(1)))
	try k.eat(Mr.m1(Hq.create(Bx.create(1), q: Bx.create(2)))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMr(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v5-unique-case-overwritten -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v5-unique-case-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uk
	a(x Rl)
	k(t Tk)
end 'Uk'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	var u = Uk.k(Tk.create(1))
	u = Uk.a(Rl.create(1))
	match u 'x1'
		a(x) then x.fin(1)
		k then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v6-iso-unique-case-overwritten -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v6-iso-unique-case-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ui
	a(x Rl)
	k(t Tk)
end 'Ui'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	var u = Ui.k(Tk.create(1))
	u = Ui.a(Rl.create(1))
	match u 'x1'
		a(x) then x.fin(1)
		k then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v7-union-holding-union-none -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v7-union-holding-union-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

union Un
	a(x Rl)
	n(u Sh)
end 'Un'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function eatUn(p Un)
	match p 'x1'
		a(x) then x.fin(1)
		n(u) then eatSh(u)
	end 'x1'
end 'eatUn'

function main() returns ExitCode
	var u = Un.n(Sh.none)
	u = Un.a(Rl.create(1))
	eatUn(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:60:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v8-union-holding-held-union -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v8-union-holding-held-union` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

union Un
	a(x Rl)
	n(u Sh)
end 'Un'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function eatUn(p Un)
	match p 'x1'
		a(x) then x.fin(1)
		n(u) then eatSh(u)
	end 'x1'
end 'eatUn'

function main() returns ExitCode
	var u = Un.n(Sh.held(Rl.create(1)))
	u = Un.a(Rl.create(2))
	eatUn(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:60:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v9-isolated-plain-case -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v9-isolated-plain-case` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uh
	a(x Rl)
	h(b Bx)
	z
end 'Uh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
end 'takeB'

function eatUh(p Uh)
	match p 'x1'
		a(x) then x.fin(1)
		h(b) then takeB(b)
		z then break
	end 'x1'
end 'eatUh'

function main() returns ExitCode
	var u = Uh.h(Bx.create(1))
	u = Uh.z
	eatUh(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v10-no-payload-case-of-three -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v10-no-payload-case-of-three` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uq
	z
	r(x Rl)
	s(b Bx)
end 'Uq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatUq(p Uq)
	match p 'x1'
		z then break
		r(x) then x.fin(1)
		s(b) then b.n = 1
	end 'x1'
end 'eatUq'

function main() returns ExitCode
	var u = Uq.z
	u = Uq.r(Rl.create(1))
	eatUq(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v11-plain-payload-case -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v11-plain-payload-case` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uq
	z
	r(x Rl)
	s(b Bx)
end 'Uq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatUq(p Uq)
	match p 'x1'
		z then break
		r(x) then x.fin(1)
		s(b) then b.n = 1
	end 'x1'
end 'eatUq'

function main() returns ExitCode
	var u = Uq.s(Bx.create(1))
	u = Uq.r(Rl.create(1))
	eatUq(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v12-plain-payload-aliased -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v12-plain-payload-aliased` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Uq
	z
	r(x Rl)
	s(b Bx)
end 'Uq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatUq(p Uq)
	match p 'x1'
		z then break
		r(x) then x.fin(1)
		s(b) then b.n = 1
	end 'x1'
end 'eatUq'

function main() returns ExitCode
	let b = Bx.create(1)
	var u = Uq.s(b)
	u = Uq.r(Rl.create(1))
	b.n = 3
	eatUq(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v21-vacant-loop-fill-then-none -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v21-vacant-loop-fill-then-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	var i = 3 as Num
	while i != 0 'w1'
		if lg(1) != 0 'i2'
			u = Sh.held(Rl.create(i))
		end 'i2' else 'e3'
			u = Sh.none
		end 'e3'
		i = lg(0)
	end 'w1'
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:55:4: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
error E3223: <fragment>:57:4: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v22-vacant-loop-break-held -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v22-vacant-loop-break-held` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	let i = 3 as Num
	while i != 0 'w1'
		u = Sh.held(Rl.create(i))
		break
	end 'w1'
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:53:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v23-vacant-loop-continue -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v23-vacant-loop-continue` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	var i = 3 as Num
	while i != 0 'w1'
		u = Sh.none
		u = Sh.held(Rl.create(i))
		i = lg(0)
		continue
	end 'w1'
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:54:3: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v24-vacant-for-loop -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v24-vacant-for-loop` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let xs = NumArray.create(0)
	xs.push(1)
	xs.push(2)
	var u = Sh.none
	for x in xs 'f1'
		u = Sh.none
		if lg(x) != 0 'i2'
			u = Sh.held(Rl.create(x))
		end 'i2'
	end 'f1'
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:57:3: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v29-vacant-shadow-same-scope -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v29-vacant-shadow-same-scope` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	if lg(1) != 0 'i1'
		let u = Sh.held(Rl.create(1))
		eatSh(u)
	end 'i1'
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v33-vacant-moved-then-refilled-then-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	let w = u
	u = Sh.held(Rl.create(1))
	u = Sh.none
	eatSh(w)
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:50:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v34-vacant-cond -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v34-vacant-cond` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.none
	if lg(1) != 0 'i1'
		u = Sh.held(Rl.create(1))
	end 'i1' else 'e2'
		u = Sh.none
	end 'e2'
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:57:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v35-vacant-match-arm-join -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v35-vacant-match-arm-join` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let w = Sh.held(Rl.create(2))
	var u = Sh.none
	match w 'x1'
		none then u = Sh.none
		held(q) then u = Sh.held(q)
	end 'x1'
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:53:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v37-vacant-return-path -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v37-vacant-return-path` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function f(c Num)
	var u = Sh.none
	if c != 0 'i1'
		u = Sh.held(Rl.create(1))
		return
	end 'i1'
	u = Sh.none
	eatSh(u)
end 'f'

function main() returns ExitCode
	f(lg(1))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:54:3: this drops 'u', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v39-vacant-scope-end-none -->
<!-- skip: language difference: an assignment to a variable of a union drops the value the variable holds by its type, so a union that has a case with a payload that cannot be dropped cannot be overwritten, whichever case it holds (README, Where it differs from Maxon) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `v39-vacant-scope-end-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	var u = Sh.none
	u = Sh.none
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-v40-vacant-scope-end-after-if -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v40-vacant-scope-end-after-if` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = Sh.none
	if lg(1) != 0 'i1'
		u = Sh.held(Rl.create(1))
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:48:2: this drops 'u', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v44-vacant-pair-none-overwrite-pair -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v44-vacant-pair-none-overwrite-pair` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sp
	none
	pair(a Rl, b Rl)
end 'Sp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	var u = Sp.none
	u = Sp.pair(Rl.create(1), b: Rl.create(2))
	u = Sp.none
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:42:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v45-vacant-twice-with-held-between-in-expr -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v45-vacant-twice-with-held-between-in-expr` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function idSh(s Sh) returns Sh
	return s
end 'idSh'

function main() returns ExitCode
	var u = Sh.none
	u = idSh(u)
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:53:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-v46-vacant-assign-from-call-returning-u -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v46-vacant-assign-from-call-returning-u` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function mkH(s Sh) returns Sh
	eatSh(s)
	return Sh.held(Rl.create(3))
end 'mkH'

function main() returns ExitCode
	var u = Sh.none
	u = mkH(u)
	u = Sh.none
	eatSh(u)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:54:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ag-r1-refill-before-payload-moved-into-it -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r1-refill-before-payload-moved-into-it` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	var u = Sh.held(Rl.create(1))
	match consumes u 'x1'
		none then u = Sh.none
		held(q) then u = Sh.held(q)
	end 'x1'
	eatSh(u)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-l5-wrap-no-window -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `l5-wrap-no-window` of redteamAG.hand_ag8, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let u = Mx.m0(Rl.create(1)) as Mx
	match consumes u 'x1'
		m0(x) then useS(x.wrap())
		m1(y) then takeB(y.clone())
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i1-handback-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i1-handback-in-loop` of redteamAH.hand_ah2, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(consumes u Sh)
		match consumes u 'x1'
			none then break
			held(q) then q.fin(1)
		end 'x1'
	end 'eat'
end 'Kb'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let a = spawn Kb.create(0)
	var i = 1 as Num
	var j = 1 as Num
	while i != 0 'w1'
		let u = Sh.held(Rl.create(1))
		try a.eat(u) otherwise (sendFailure) 'h2'
			match consumes sendFailure 'x3'
				serviceStopped(z) then eatSh(z)
			end 'x3'
		end 'h2'
		i = j
		j = lg(0)
	end 'w1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-m-call-keep -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-call-keep` of redteamAH.hand_ah3, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep.clone(), item: item}
	end 'create'
end 'Wo'

function f(mutates w Wo, consumes u Mp)
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1(y) then w.keep = y.clone()
	end 'x1'
end 'f'

function main() returns ExitCode
	var h = Wo.create(Bx.create(0), item: Bx.create(1)) as Wo
	f(h, u: Mp.m1(Bx.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-w-call-arg-match -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-ONECALL`; the compiler refuses it with E3201. Model program `w-call-arg-match` of redteamAH.hand_ah4, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function put(w Wo, b Bx)
	w.keep = b
end 'put'

function main() returns ExitCode
	let h = Wo.create(Bx.create(0), item: Bx.create(1)) as Wo
	let u = Mp.m1(Bx.create(1)) as Mp
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then put(h, b: y)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3201: <fragment>:65:24: 'y' is mutable outside 'h'; a call into an isolated region takes values, immutable or isolated
```

<!-- test: model-hand-ah-i3-value-read-in-init-path -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-value-read-in-init-path` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let w = Bx.create(1)
	let u = Mp.m1(Bx.create(w.n)) as Mp
	w.n = 3
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-call-keeping-fresh -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-call-keeping-fresh` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function mkMpFrom(b Bx) returns Mp
	return Mp.m1(b)
end 'mkMpFrom'

function main() returns ExitCode
	let w = Bx.create(1)
	let u = mkMpFrom(w) as Mp
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-call-keeping-fresh-wo -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-call-keeping-fresh-wo` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function mkMqFrom(w Wo) returns Mq
	return Mq.m1(w)
end 'mkMqFrom'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	let u = mkMqFrom(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-peek-before -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `i3-peek-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function peekBx(b Bx) returns Num
	return b.n
end 'peekBx'

function main() returns ExitCode
	let w = Bx.create(1)
	_ = peekBx(w)
	let u = Mp.m1(w) as Mp
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:54:10: 'Mp.m1(w) as isolated Mp' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-i3-assign-before -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-assign-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	var w = Bx.create(1)
	w = Bx.create(2)
	let u = Mp.m1(w) as Mp
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-field-write-before -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-field-write-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	w.keep.n = 4
	let u = Mq.m1(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 2
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-field-replace-before -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `i3-field-replace-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	w.keep = Bx.create(5)
	let u = Mq.m1(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 2
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:59:10: 'Mq.m1(w) as isolated Mq' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-i4-take-in-both-arms -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i4-take-in-both-arms` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeBx(consumes b Bx)
end 'takeBx'

function f(consumes u Mp)
	match consumes u 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeBx(y.clone())
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Mp.m1(Bx.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-array-push-clean -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-array-push-clean` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Ma
	m0(x Rl)
	m1(y BxArray)
end 'Ma'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	let a = BxArray.create(0)
	a.push(Bx.create(1))
	a.push(Bx.create(2))
	let u = Ma.m1(a) as Ma
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.push(Bx.create(3))
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:52:10: 'Ma.m1(a) as isolated Ma' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-b-record-field-store -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-record-field-store` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mq
	m0(x Rl)
	m1(y Wo)
end 'Mq'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

function main() returns ExitCode
	let w = Wo.create(Bx.create(0), item: Bx.create(1))
	w.keep = Bx.create(5)
	let u = Mq.m1(w) as Mq
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.keep.n = 3
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:59:10: 'Mq.m1(w) as isolated Mq' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-b-record-two-stores -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-record-two-stores` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

function main() returns ExitCode
	let w = Hq.create(Bx.create(0), q: Bx.create(1))
	w.p = Bx.create(5)
	w.q = Bx.create(6)
	let u = Mr.m1(w) as Mr
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.p.n = 3
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:60:10: 'Mr.m1(w) as isolated Mr' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-b-record-push-into-field-array-union -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-record-push-into-field-array-union` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mb
	m0(x Rl)
	m1(y Bag)
end 'Mb'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Bag
	var xs as BxArray
	var n as Num

	static function create(xs BxArray, n Num) returns Self
		return Self{xs: xs, n: n}
	end 'create'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create(BxArray.create(0), n: 0)
	b.xs.push(Bx.create(1))
	let u = Mb.m1(b) as Mb
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:60:10: 'Mb.m1(b) as isolated Mb' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-b-record-method-call -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-record-method-call` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mc
	m0(x Rl)
	m1(y Ctr)
end 'Mc'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Ctr
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	function inc()
		self.k = lg(1)
	end 'inc'
end 'Ctr'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let c = Ctr.create(0)
	c.inc()
	let u = Mc.m1(c) as Mc
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.k = 3
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:58:10: 'Mc.m1(c) as isolated Mc' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-b-two-phase -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `b-two-phase` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mr
	m0(x Rl)
	m1(y Hq)
end 'Mr'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hq
	var p as Bx
	var q as Bx

	static function create(p Bx, q Bx) returns Self
		return Self{p: p, q: q}
	end 'create'
end 'Hq'

function main() returns ExitCode
	let a = Bx.create(1)
	let b = Hq.create(a, q: Bx.create(2))
	_ = Mr.m1(b) as Mr
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:59:10: 'Mr.m1(b) as isolated Mr' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ah-hb-handle-read-after-try -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-handle-read-after-try` of redteamAH.hand_ah9, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

service Sk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function take(consumes b Bx)
	end 'take'
	export function takeW(consumes w Wo)
	end 'takeW'
end 'Sk'

service Bm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(u Mp, k Sk.handle)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'eat'

	export function eatN(u Mp, nV Num)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'eatN'
end 'Bm'

function eatMp(p Mp)
	match p 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let bm = spawn Bm.create(0)
	let k = spawn Sk.create(0)
	let u = Mp.m1(Bx.create(1)) as Mp
	try bm.eat(u, k: k.handle) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z, _) then eatMp(z)
		end 'x2'
	end 'h1'
	try k.take(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-hb-handle-not-read -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hb-handle-not-read` of redteamAH.hand_ah9, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep, item: item}
	end 'create'
end 'Wo'

service Sk
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function take(consumes b Bx)
	end 'take'
	export function takeW(consumes w Wo)
	end 'takeW'
end 'Sk'

service Bm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eat(u Mp, k Sk.handle)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'eat'

	export function eatN(u Mp, nV Num)
		match u 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 1
		end 'x1'
	end 'eatN'
end 'Bm'

function eatMp(p Mp)
	match p 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let bm = spawn Bm.create(0)
	let k = spawn Sk.create(0)
	let u = Mp.m1(Bx.create(1)) as Mp
	try bm.eat(u, k: k.handle) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z, _) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a5-iso-mp-aliased -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a5-iso-mp-aliased` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function isoMp(m Mp)
	let u = m as Mp
	match u 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'isoMp'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	isoMp(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:48:10: 'm as isolated Mp' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-a6-take-mp-iso-param-aliased -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a6-take-mp-iso-param-aliased` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	takeMpI(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:57:10: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-ai-a10-iso-rp-aliased -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a10-iso-rp-aliased` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

function isoRp(r RpL)
	let u = r as RpL
	u.fin(1)
end 'isoRp'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = RpL.create(bV, code: 1)
	isoRp(r)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:27:10: 'r as isolated RpL' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-a11-take-rp-iso-param -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a11-take-rp-iso-param` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

function takeRpI(consumes r RpL)
	r.fin(1)
end 'takeRpI'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = RpL.create(bV, code: 1)
	takeRpI(r)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:33:10: 'r' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-ai-a18-consuming-self-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a18-consuming-self-send` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rs
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'

	function go(consumes self, k Sm2.handle)
		try k.takeS(self) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped(q) then q.fin()
			end 'x2'
		end 'h1'
	end 'go'
	function fin(destructs self)
	end 'fin'
end 'Rs'

service Sm2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(r Rs)
		r.fin()
	end 'takeS'
end 'Sm2'

function main() returns ExitCode
	let k = spawn Sm2.create(0)
	let bV = Bx.create(1)
	let r = Rs.create(bV)
	r.go(k)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:20:15: 'self' crosses to the service it is sent to only as the whole of its region, and 'Rs' is not closed: 'Rs.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ai-a20-consuming-self-isolate -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a20-consuming-self-isolate` of redteamAI.hand_ai6, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rs
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'

	function iso(destructs self)
		let ignored1 = self as Rs
	end 'iso'
end 'Rs'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = Rs.create(bV)
	r.iso()
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:20:11: 'self as isolated Rs' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-h1-send-from-owned-param -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-send-from-owned-param` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 2
		end 'x1'
	end 'takeI'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function sendIso(m Mp, k Sm.handle)
	try k.takeI(m) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
end 'sendIso'

function main() returns ExitCode
	let k = spawn Sm.create(0)
	let b = Bx.create(1)
	let m = Mp.m1(b)
	sendIso(m, k: k)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:70:14: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-ai-h1-relay-to-isolated-param -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-relay-to-isolated-param` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function relay(m Mp)
	takeMpI(m)
end 'relay'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	relay(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:10: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-ai-h1-record-isolated-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-record-isolated-result` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function iso(consumes self) returns RpL
		let u = self as RpL
		return u
	end 'iso'
end 'RpL'

function isoR(r RpL) returns RpL
	let u = r as RpL
	return u
end 'isoR'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = RpL.create(bV, code: 1)
	let u = isoR(r)
	u.fin(1)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:26:11: 'self as isolated RpL' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
error E3200: <fragment>:32:10: 'r as isolated RpL' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-h1-consuming-self-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-consuming-self-result` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function iso(consumes self) returns RpL
		let u = self as RpL
		return u
	end 'iso'
end 'RpL'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = RpL.create(bV, code: 1)
	let u = r.iso()
	u.fin(1)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:26:11: 'self as isolated RpL' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-h1-union-isolated-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-union-isolated-result` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 2
		end 'x1'
	end 'takeI'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function isoGo(m Mp) returns Mp
	let u = m as Mp
	return u
end 'isoGo'

function main() returns ExitCode
	let k = spawn Sm.create(0)
	let b = Bx.create(1)
	let m = Mp.m1(b)
	let u = isoGo(m)
	try k.takeI(u) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:70:10: 'm as isolated Mp' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-ai-h1-control-fresh -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `h1-control-fresh` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 2
		end 'x1'
	end 'takeI'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function sendIso(m Mp, k Sm.handle)
	try k.takeI(m) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
end 'sendIso'

function main() returns ExitCode
	let k = spawn Sm.create(0)
	let m = Mp.m1(Bx.create(1))
	sendIso(m, k: k)
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:70:14: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-rn-let -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `rn-let` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function f(m Mp)
	let u = m
	takeMpI(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:60:10: 'u' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-rn-assign -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `rn-assign` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function f(m Mp)
	var u = Mp.m0(Rl.create(1))
	eatMp(u)
	u = m
	takeMpI(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:62:10: 'u' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-rn-chain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `rn-chain` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	let u = m
	let w = u
	let z = w as Mp
	eatMp(z)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:57:10: 'w as isolated Mp' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-aj-rn-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `rn-merge` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	let u = m
	// TODO: 'merge' region expressions are not supported in minimaxon
	let z = merge u
	eatMp(z)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:56:10: 'u' is not an isolated value; `merge` moves an isolated region into the current one
```

<!-- test: model-hand-aj-rn-cond -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3200. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `rn-cond` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function f(m Mp, m2 Mp)
	takeMpI((m if lg(1) != 0 else m2))
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	let m2 = Mp.m0(Rl.create(1))
	f(m, m2: m2)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:63:10: '(m if lg(1) != 0 else m2)' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-ret-direct -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `ret-direct` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function g(m Mp) returns Mp
	return m
end 'g'

function f(m Mp)
	let u = g(m)
	takeMpI(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:59:9: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated Mp`, or pass a copy
```

<!-- test: model-hand-aj-ret-rename -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `ret-rename` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function g(m Mp) returns Mp
	let u = m
	return u
end 'g'

function f(m Mp)
	let u = g(m)
	takeMpI(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:60:9: 'u' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated Mp`, or pass a copy
```

<!-- test: model-hand-aj-recv-direct -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `recv-direct` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpM
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function iso(consumes self) returns RpM
		return self
	end 'iso'
end 'RpM'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = RpM.create(bV, code: 1)
	let u = r.iso()
	u.fin(1)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:26:10: 'self' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated RpM`, or pass a copy
```

<!-- test: model-hand-aj-spawn-iso -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `spawn-iso` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sq
	var n as Num

	static function create(consumes m Mp) returns Self
		eatMp(m)
		return Self{n: 1}
	end 'create'

	export function peek() returns Num
		return 1
	end 'peek'
end 'Sq'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	_ = spawn Sq.create(m)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:68:26: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-spawn-plain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `spawn-plain` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sq2
	var n as Num

	static function create(m Mp) returns Self
		eatMp(m)
		return Self{n: 1}
	end 'create'

	export function peek() returns Num
		return 1
	end 'peek'
end 'Sq2'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	_ = spawn Sq2.create(m)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:68:27: 'm' crosses to the service the `spawn` starts only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-aj-spawn-rename -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `spawn-rename` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sq
	var n as Num

	static function create(consumes m Mp) returns Self
		eatMp(m)
		return Self{n: 1}
	end 'create'

	export function peek() returns Num
		return 1
	end 'peek'
end 'Sq'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	let u = m
	_ = spawn Sq.create(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:69:26: 'u' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-send-rename -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `send-rename` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		eatMp(m)
	end 'takeI'

	export function take(m Mp)
		eatMp(m)
	end 'take'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	let k = spawn Sm.create(0)
	let u = m
	try k.takeI(u) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:73:14: 'u' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-aj-send-plain-rename -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `send-plain-rename` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		eatMp(m)
	end 'takeI'

	export function take(m Mp)
		eatMp(m)
	end 'take'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function f(m Mp)
	let k = spawn Sm.create(0)
	let u = m
	try k.take(u) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:73:13: 'u' crosses to the service it is sent to only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-aj-handback-iso -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `handback-iso` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		eatMp(m)
	end 'takeI'

	export function take(m Mp)
		eatMp(m)
	end 'take'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	eatMp(m)
end 'takeMpI'

function f(m Mp)
	let k = spawn Sm.create(0)
	try k.take(Mp.m0(Rl.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then takeMpI(q)
		end 'x2'
	end 'h1'
	eatMp(m)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let m = Mp.m1(b)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-arr-unique-plain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `arr-unique-plain` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union La2
	g0(x Rl)
	g1(xs TqArray)
end 'La2'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var p as Bx

	static function create(p Bx) returns Self
		return Self{p: p}
	end 'create'
end 'Tq'

function eatL(m La2)
	match m 'x1'
		g0(x) then x.fin(1)
		g1 then break
	end 'x1'
end 'eatL'

function f(m La2)
	let u = m as La2
	eatL(u)
end 'f'

function main() returns ExitCode
	let b = Bx.create(1)
	let a = TqArray.create(0)
	a.push(Tq.create(b))
	let m = La2.g1(a)
	f(m)
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:64:10: 'm as isolated La2' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-aj-iso-field-own -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `iso-field-own` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Wo
	var keep as Bx
	var item as Bx

	static function create(keep Bx, consumes item Bx) returns Self
		return Self{keep: keep.clone(), item: item}
	end 'create'
end 'Wo'

type RiL
	var w as Wo
	var code as Num

	static function create(consumes w Wo, code Num) returns Self
		return Self{w: w, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'RiL'

function f(consumes r RiL)
	let u = r as RiL
	u.fin(1)
end 'f'

function main() returns ExitCode
	let r = RiL.create(Wo.create(Bx.create(1), item: Bx.create(2)), code: 1)
	f(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-svc-leaf -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `svc-leaf` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

union Ls
	s0(x Rl)
	s1(s Sm.handle)
end 'Ls'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		eatMp(m)
	end 'takeI'

	export function take(m Mp)
		eatMp(m)
	end 'take'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function eatLs(m Ls)
	match m 'x1'
		s0(x) then x.fin(1)
		s1 then break
	end 'x1'
end 'eatLs'

function f(m Ls)
	let u = m as Ls
	eatLs(u)
end 'f'

function main() returns ExitCode
	let sm = spawn Sm.create(0)
	let m = Ls.s1(sm.handle)
	f(m)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-lmb-forward-plain -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `lmb-forward-plain` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useH(h Sh)
	match h 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
end 'useH'

function mkSh() returns Sh
	return Sh.held(Rl.create(1))
end 'mkSh'

function g2(mutates r Sh)
	useH(r)
end 'g2'

function main() returns ExitCode
	var s = mkSh()
	g2(s)
	useH(s)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:51:2: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:57:2: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-aj-lmb-match-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `lmb-match-consume` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useH(h Sh)
	match h 'x1'
		none then break
		held(r) then r.fin(1)
	end 'x1'
end 'useH'

function mkSh() returns Sh
	return Sh.held(Rl.create(1))
end 'mkSh'

function g2(mutates r Sh)
	match r 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'g2'

function main() returns ExitCode
	var s = mkSh()
	g2(s)
	useH(s)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:52:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:60:2: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ak-byref-linear-control -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `byref-linear-control` of redteamAK.hand_ak2, in capmodel `reggio/REPORTRTAK.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function g(mutates r Sh)
	match r 'x1'
		none then break
		held(q) then q.set(2)
	end 'x1'
end 'g'

function main() returns ExitCode
	var s = Sh.held(Rl.create(1))
	g(s)
	eatSh(s)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:48:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:56:2: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-an-h1-shadow -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h1-shadow` of redteamAN.hand_an1, in capmodel `reggio/REPORTRTAN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

service Sr
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(r RpL)
		r.fin(1)
	end 'take'

	export function takeI(consumes r RpL)
		r.fin(1)
	end 'takeI'
end 'Sr'

function main() returns ExitCode
	let k = spawn Sr.create(0, keep: Bx.create(0))
	let q = Bx.create(3)
	try k.take(RpL.create(Bx.create(1), code: 1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	q.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-g1-lin-with-closed-record-field -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `g1-lin-with-closed-record-field` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Rf
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rf'

service SRf
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(consumes x Rf)
		x.fin()
	end 'take'
end 'SRf'

function main() returns ExitCode
	let r = Rf.create(Tk.create(1))
	_ = r.peek()
	_ = r.peek()
	let s = spawn SRf.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin()
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-g1-lin-with-plain-field -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `g1-lin-with-plain-field` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rg
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rg'

service SRg
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(x Rg)
		x.fin()
	end 'take'
end 'SRg'

function main() returns ExitCode
	let bV = Bx.create(1)
	let r = Rg.create(bV)
	_ = r.peek()
	let s = spawn SRg.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin()
		end 'x2'
	end 'h1'
	bV.n = 2
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:45:13: 'r' crosses to the service it is sent to only as the whole of its region, and 'Rg' is not closed: 'Rg.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-lin-closed-then-alias -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `g1-lin-closed-then-alias` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Rf
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
	function fin(destructs self)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'

	function tk() returns Tk
		return self.t
	end 'tk'
end 'Rf'

service SRf
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(x Rf)
		x.fin()
	end 'take'
end 'SRf'

function main() returns ExitCode
	let r = Rf.create(Tk.create(1))
	let a = r.tk()
	let s = spawn SRf.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin()
		end 'x2'
	end 'h1'
	a.n = 2
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:28:10: cannot return a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
error E3214: <fragment>:46:6: cannot bind 'a' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ap-s5-linear-swap -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-WHERE`; the compiler refuses it with E3224. Model program `s5-linear-swap` of redteamAP.hand_ap3, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Hl is noncopyable
	var s as Sh

	static function create(s Sh) returns Self
		return Self{s: s}
	end 'create'
end 'Hl'

function main() returns ExitCode
	let h = Hl.create(Sh.held(Rl.create(1)))
	match h.s 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:40:6: the field 's' holds a linear value, and a linear value lives only in locals, parameters and message arguments: a field would keep it past the code that must consume it
error E3224: <fragment>:50:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-ap-m1-both-arms-call-moves -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-both-arms-call-moves` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function idRl(consumes x Rl) returns Rl
	return x
end 'idRl'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = (idRl(r) if lg(1) != 0 else idRl(r))
	c.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-arms-finalize-different -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m1-arms-finalize-different` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function finI(x Rl) returns Num
	x.fin(1)
	return 1
end 'finI'

function main() returns ExitCode
	let r = Rl.create(1)
	let q = Rl.create(2)
	_ = (finI(r) if lg(1) != 0 else finI(q))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:46:19: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m1-arms-finalize-one-names-other` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function finI(x Rl) returns Num
	x.fin(1)
	return 1
end 'finI'

function main() returns ExitCode
	let r = Rl.create(1)
	_ = (finI(r) if lg(1) != 0 else 5)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:45:19: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other-b -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m1-arms-finalize-one-names-other-b` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function finI(x Rl) returns Num
	x.fin(1)
	return 1
end 'finI'

function main() returns ExitCode
	let r = Rl.create(1)
	_ = (finI(r) if lg(1) != 0 else r.peek())
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:45:19: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other-c -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m1-arms-finalize-one-names-other-c` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function finI(x Rl) returns Num
	x.fin(1)
	return 1
end 'finI'

function main() returns ExitCode
	let r = Rl.create(1)
	_ = (finI(r) if lg(0) != 0 else r.peek())
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ap-m1-cond-loop-linear -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `m1-cond-loop-linear` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var r = Rl.create(1)
	var k = 2 as Num
	while k != 0 'w1'
		let c = (r if lg(1) != 0 else r)
		c.fin(1)
		r = Rl.create(2)
		k = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:47:2: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa14-v-fill-nonvacant -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3196. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `v-fill-nonvacant` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function f(consumes z Sh)
	var v = Sh.held(Rl.create(2))
	v = z
	eatSh(v)
end 'f'

function main() returns ExitCode
	f(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:48:6: cannot store an isolated 'Sh' into 'v', which holds a mutable 'Sh'; `merge` it first
```

<!-- test: model-hand-fa14-v-fill-vacant-one-path -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3196. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `v-fill-vacant-one-path` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function f(consumes z Sh)
	var v = Sh.none
	if lg(1) != 0 'i1'
		v = Sh.held(Rl.create(2))
	end 'i1'
	v = z
	eatSh(v)
end 'f'

function main() returns ExitCode
	f(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:55:6: cannot store an isolated 'Sh' into 'v', which holds a mutable 'Sh'; `merge` it first
```

<!-- test: model-hand-fa14-v-fill-then-assign-again -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `v-fill-then-assign-again` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(p Sh)
	match p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function f(consumes z Sh)
	var v = Sh.none
	v = z
	v = Sh.none
	eatSh(v)
end 'f'

function main() returns ExitCode
	f(Sh.held(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:49:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa14-l-fn-param-send-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l-fn-param-send-twice` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Zr
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Rl)
		r.fin(1)
	end 'take'

	export function takeS(consumes s Sn)
		useS(s)
	end 'takeS'
end 'Zr'

function useS(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function sendIt(consumes r Rl, a Zr.handle)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
		end 'x4'
	end 'h3'
end 'sendIt'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	sendIt(Rl.create(0), a: a)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:64:13: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-l-borrowed-self-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `l-borrowed-self-send` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(a Zr2.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped(q) then q.g()
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Zr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Fz)
		t.g()
	end 'take'
end 'Zr2'

function main() returns ExitCode
	let a = spawn Zr2.create(0)
	let t = Fz.create(0)
	t.f(a)
	t.g()
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:12:14: cannot hand 'self' to argument `t` of the message `Zr2.take`: it keeps a unique value, and 'self' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-fa14-l-self-then-self -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l-self-then-self` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Zr2.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped(q) then q.g()
			end 'x2'
		end 'h1'
		self.g()
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Zr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Fz)
		t.g()
	end 'take'
end 'Zr2'

function main() returns ExitCode
	let a = spawn Zr2.create(0)
	let t = Fz.create(0)
	t.f(a)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:18:3: use of moved value 'self': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-l-self-no-handback -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3223. Model program `l-self-no-handback` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Zr2.handle)
		try a.take(self) otherwise ignore
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Zr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Fz)
		t.g()
	end 'take'
end 'Zr2'

function main() returns ExitCode
	let a = spawn Zr2.create(0)
	let t = Fz.create(0)
	t.f(a)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:12:3: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa14-l-param-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `l-param-dropped` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eat(r Rl)
	_ = r.peek()
end 'eat'

function main() returns ExitCode
	eat(Rl.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:34:10: this drops 'r', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa14-own-consuming-self-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-consuming-self-send` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn2
	none
	has(r Fz)
end 'Sn2'

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Zr2.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.g()
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'

	function h(consumes self)
		self.g()
	end 'h'

	function w(consumes self) returns Sn2
		return Sn2.has(self)
	end 'w'
end 'Fz'

service Zr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Fz)
		t.g()
	end 'take'
end 'Zr2'

function main() returns ExitCode
	let a = spawn Zr2.create(0)
	let t = Fz.create(0)
	t.f(a)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-consuming-self-send-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-consuming-self-send-in-loop` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn2
	none
	has(r Fz)
end 'Sn2'

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function f(consumes self, a Zr2.handle)
		try a.take(self) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.g()
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'

	function h(consumes self)
		self.g()
	end 'h'

	function w(consumes self) returns Sn2
		return Sn2.has(self)
	end 'w'
end 'Fz'

service Zr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Fz)
		t.g()
	end 'take'
end 'Zr2'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let a = spawn Zr2.create(0)
	var i = 2 as Num
	var t = Fz.create(0)
	while i != 0 'w1'
		t.f(a)
		t = Fz.create(1)
		i = lg(0)
	end 'w1'
	t.g()
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-consuming-self-dropped -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `own-consuming-self-dropped` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	function f(consumes self)
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

function main() returns ExitCode
	let t = Fz.create(0)
	t.f()
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:11:11: this drops 'self', a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa14-own-fn-param-chain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-fn-param-chain` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function a1(consumes r Rl)
	a2(r)
end 'a1'

function a2(consumes r Rl)
	a3(r)
end 'a2'

function a3(consumes r Rl)
	r.fin(1)
end 'a3'

function main() returns ExitCode
	a1(Rl.create(0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-fn-param-union -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-fn-param-union` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatU(consumes s Sn)
	match consumes s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'eatU'

function main() returns ExitCode
	eatU(Sn.notSent(Rl.create(0)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-fn-param-returned -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-fn-param-returned` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function thru(consumes r Rl) returns Rl
	return r
end 'thru'

function main() returns ExitCode
	let r = thru(Rl.create(0))
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-fn-param-sent-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `own-fn-param-sent-in-loop` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Zr
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Rl)
		r.fin(1)
	end 'take'
end 'Zr'

function lg(x Num) returns Num
	return x
end 'lg'

function sendIt(consumes r Rl, a Zr.handle)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
end 'sendIt'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	var i = 2 as Num
	while i != 0 'w1'
		sendIt(Rl.create(i), a: a)
		i = lg(0)
	end 'w1'
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-a-vf-fill-then-copy -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-vf-fill-then-copy` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function later2(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'later2'

function f(consumes z Sn)
	var v = Sn.ok
	v = z
	later2(v)
	later2(v)
end 'f'

function main() returns ExitCode
	f(Sn.notSent(Rl.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:45:9: use of moved value 'v': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-a-lp-sent-then-peeked -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-lp-sent-then-peeked` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Zr
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Rl)
		r.fin(1)
	end 'take'
end 'Zr'

function g(consumes r Rl, a Zr.handle)
	try a.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
end 'g'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	g(Rl.create(0), a: a)
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:53:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-a-lp-union-param-sent-twice -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-lp-union-param-sent-twice` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Zs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeS(s Sn)
		useS(s)
	end 'takeS'
end 'Zs'

function useS(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'useS'

function later2(s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'later2'

function g(s Sn, k Zs.handle)
	try k.takeS(s) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then later2(z)
		end 'x2'
	end 'h1'
	try k.takeS(s) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then later2(z)
		end 'x4'
	end 'h3'
end 'g'

function main() returns ExitCode
	let k = spawn Zs.create(0)
	g(Sn.notSent(Rl.create(1)), k: k)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:67:14: use of moved value 's': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-a-lp-param-then-isolated-decl-then-use -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-lp-param-then-isolated-decl-then-use` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function g(consumes r Rl)
	let u = r as Rl
	_ = r.peek()
	useI(u)
end 'g'

function main() returns ExitCode
	g(Rl.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa14-a-lp-param-assigned-then-sent -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-DROP`; the compiler refuses it with E3223. Model program `a-lp-param-assigned-then-sent` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Zr
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(r Rl)
		r.fin(1)
	end 'take'
end 'Zr'

function g(r Rl, a Zr.handle)
	var q = r
	q = Rl.create(3)
	try a.take(q) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(w) then w.fin(1)
		end 'x2'
	end 'h1'
end 'g'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	g(Rl.create(0), a: a)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:48:2: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa16-msg-send-built-from-local -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `msg-send-built-from-local` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	let b = Bx.create(1)
	try k.take(Mp.m1(b)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:73:13: 'Mp.m1(b)' crosses to the service it is sent to only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa16-msg-send-local-union -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `msg-send-local-union` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	let b = Bx.create(1)
	let m = Mp.m1(b)
	try k.take(m) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:74:13: 'm' crosses to the service it is sent to only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa16-msg-send-isolated-param -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `msg-send-isolated-param` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeI(consumes m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then y.n = 2
		end 'x1'
	end 'takeI'
end 'Sm'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm.create(0)
	let b = Bx.create(1)
	try k.takeI(Mp.m1(b)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:72:14: 'Mp.m1(b)' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa16-msg-send-fresh -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `msg-send-fresh` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa16-msg-param-handed-on -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `msg-param-handed-on` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		takeMpI(m)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then eatMp(q)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:11: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa16-handback-fresh-isolated -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `handback-fresh-isolated` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	let m = Mp.m1(Bx.create(1))
	try k.take(m) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then takeMpI(q)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa16-handback-relayed-owned-param -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `handback-relayed-owned-param` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function fwd(k Sm2.handle, m Mp)
	try k.take(m) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then takeMpI(q)
		end 'x2'
	end 'h1'
end 'fwd'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	let b = Bx.create(1)
	fwd(k, m: Mp.m1(b))
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:71:13: 'm' crosses to the service it is sent to only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa16-relay-fresh -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `relay-fresh` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function relay(m Mp)
	takeMpI(m)
end 'relay'

function main() returns ExitCode
	relay(Mp.m1(Bx.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:10: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa16-record-isolated-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `record-isolated-result` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

function isoR(r RpL) returns RpL
	let u = r as RpL
	return u
end 'isoR'

function main() returns ExitCode
	let bV = Bx.create(1)
	let u = isoR(RpL.create(bV, code: 1))
	u.fin(1)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:27:10: 'r as isolated RpL' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-fa16-consuming-self-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `consuming-self-result` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpS
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function iso(consumes self) returns RpS
		let u = self as RpS
		return u
	end 'iso'
end 'RpS'

function main() returns ExitCode
	let bV = Bx.create(1)
	let u = RpS.create(bV).iso()
	u.fin(1)
	bV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:25:11: 'self as isolated RpS' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-fa16-merge-owned-param -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `merge-owned-param` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function mg(m Mp)
	// TODO: 'merge' region expressions are not supported in minimaxon
	let z = merge m
	eatMp(z)
end 'mg'

function main() returns ExitCode
	let b = Bx.create(1)
	mg(Mp.m1(b))
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:10: 'm' is not an isolated value; `merge` moves an isolated region into the current one
```

<!-- test: model-hand-fa16-plain-finalize -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `plain-finalize` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function fin2(m Mp)
	eatMp(m)
end 'fin2'

function main() returns ExitCode
	let b = Bx.create(1)
	fin2(Mp.m1(b))
	b.n = 5
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa16-plain-relay -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `plain-relay` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function fin2(m Mp)
	eatMp(m)
end 'fin2'

function relay2(m Mp)
	fin2(m)
end 'relay2'

function main() returns ExitCode
	let b = Bx.create(1)
	relay2(Mp.m1(b))
	b.n = 5
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa16-closed-relay -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `closed-relay` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
end 'takeB'

function eatMx2(consumes m Mx)
	match consumes m 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeB(y.clone())
	end 'x1'
end 'eatMx2'

function takeMxI(consumes m Mx)
	eatMx2(m)
end 'takeMxI'

function relay3(consumes m Mx)
	takeMxI(m)
end 'relay3'

function main() returns ExitCode
	relay3(Mx.m1(Bx.create(1)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa16-closed-record-self -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `closed-record-self` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpC
	var code as Num
	var item as Bx

	static function create(code Num, consumes item Bx) returns Self
		return Self{code: code, item: item}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function iso(consumes self) returns RpC
		let u = self as RpC
		return u
	end 'iso'
end 'RpC'

function main() returns ExitCode
	let u = RpC.create(1, item: Bx.create(1)).iso()
	u.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-linear -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-linear` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function fr(r Rl)
	let u = r
	u.fin(1)
end 'fr'

function main() returns ExitCode
	let r = Rl.create(1)
	fr(r)
	let ignored1 = r.code
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:10: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa17-m-consume -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m-consume` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function f(mutates r Rl)
	r.fin(1)
end 'f'

function main() returns ExitCode
	var r = Rl.create(1)
	f(r)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:35:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-fa17-m-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-SEND`; the compiler refuses it with E3214, E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m-send` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(r Rl)
		r.fin(1)
	end 'go'
end 'S'

function f(mutates r Rl, s S.handle)
	try s.go(r) otherwise ignore
end 'f'

function main() returns ExitCode
	let s = spawn S.create(0)
	var r = Rl.create(1)
	f(r, s: s)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:51:11: cannot hand 'r' to argument `r` of the message `S.go`: it keeps a unique value, and 'r' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
error E3224: <fragment>:58:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-fa17-m-relay-owned -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m-relay-owned` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function keepI(r Rl)
	r.fin(1)
end 'keepI'

function f(mutates r Rl)
	keepI(r)
end 'f'

function main() returns ExitCode
	var r = Rl.create(1)
	f(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:39:2: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
error E3224: <fragment>:45:4: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-fa17-m-let-arg -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R1-LET`; the compiler refuses it with E2013. Model program `m-let-arg` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function g(mutates r Rl)
	r.set(3)
end 'g'

function main() returns ExitCode
	let r = Rl.create(1)
	g(r)
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:40:2: 'r' is a let and cannot be passed to the `mutable` parameter 'r'; bind it to a `var`
```

<!-- test: model-hand-fa17-m-owned-control -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-owned-control` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function f(consumes r Rl)
	r.fin(1)
end 'f'

function main() returns ExitCode
	let r = Rl.create(1)
	f(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-m-union -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3224. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m-union` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function f(mutates s Sn)
	match s 'x1'
		ok then break
		notSent(r) then r.fin(1)
	end 'x1'
end 'f'

function main() returns ExitCode
	var s = Sn.notSent(Rl.create(1))
	f(s)
	return 0
end 'main'
```
```maxoncstderr
error E3224: <fragment>:36:3: this linear value is only lent to this code (a parameter of a function that does not take it, or `self` of a method that does not take `consuming self`), and only the code that owns a linear value consumes it
```

<!-- test: model-hand-fa21-r3-local-result -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r3-local-result` of redteamFA21.hand_fa21, in capmodel `reggio/REPORTFA21.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

type Lq
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b.clone()}
	end 'create'

	function take(destructs self) returns Bx
		let x = self.b
		return x
	end 'take'

	function whole(destructs self) returns Ko
		let o = Ko.create(self.b, n: 1)
		return o
	end 'whole'

	function look() returns Bx
		return self.b.clone()
	end 'look'
end 'Lq'

function main() returns ExitCode
	let q = Lq.create(1, b: Bx.create(2))
	var bV = q.take()
	bV.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p3-msg-to-iso-param -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-to-iso-param` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		takeMpI(m)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:11: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa23-p3-msg-send-on -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-send-on` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

service Sm3
	var n as Num
	var k as Sm2.handle

	static function create(n Num, k Sm2.handle) returns Self
		return Self{n: n, k: k}
	end 'create'

	export function take(m Mp)
		let s = self.k
		try s.take(m) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped(z) then eatMp(z)
			end 'x2'
		end 'h1'
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let s = spawn Sm2.create(0, keep: Bx.create(0))
	let kV = spawn Sm3.create(0, k: s.handle)
	try kV.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:73:14: 'm' crosses to the service it is sent to only as the whole of its region, and 'Mp' is not closed: 'Mp.y' is a plain 'Bx' that other code may still name. Declare 'y' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa23-p3-msg-iso-local -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-iso-local` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		let q = m as Mp
		eatMp(q)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:11: 'm as isolated Mp' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; initialize it with a fresh value, a clean call, a `swap` or an `isolated` local, or pass a copy
```

<!-- test: model-hand-fa23-p3-msg-rename -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-rename` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		let q = m
		takeMpI(q)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:56:11: 'q' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa23-p3-msg-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-merge` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		// TODO: 'merge' region expressions are not supported in minimaxon
		let z = merge m
		eatMp(z)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:55:11: 'm' is not an isolated value; `merge` moves an isolated region into the current one
```

<!-- test: model-hand-fa23-p3-msg-payload-iso -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-payload-iso` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then takeB(y)
		end 'x1'
	end 'take'
end 'Sm3'

function takeB(consumes b Bx)
end 'takeB'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:57:21: 'y' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa23-p3-msg-record -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-msg-record` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

service Sr2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(r RpL)
		takeRI(r)
	end 'take'
end 'Sr2'

function takeRI(consumes r RpL)
	r.fin(1)
end 'takeRI'

function main() returns ExitCode
	let k = spawn Sr2.create(0)
	try k.take(RpL.create(Bx.create(1), code: 1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then z.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:34:10: 'r' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa23-p3-factory -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `p3-factory` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sf3
	var n as Num

	static function create(m Mp) returns Self
		takeMpI(m)
		return Self{n: 1}
	end 'create'

	export function p() returns Num
		return 1
	end 'p'
end 'Sf3'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	_ = spawn Sf3.create(Mp.m1(Bx.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:51:11: 'm' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa23-p3-ok-local-use -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p3-ok-local-use` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(m Mp)
		eatMp(m)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p3-ok-stored-plain -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p3-ok-stored-plain` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p3-ok-marked -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p3-ok-marked` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes m Mp)
		takeMpI(m)
	end 'take'
end 'Sm3'

function eatMp(m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 1
	end 'x1'
end 'eatMp'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p3-ok-closed -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p3-ok-closed` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mx
	m0(x Rl)
	m1(y Bx)
end 'Mx'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes m Mx)
		let q = m as Mx
		eatMx(q)
	end 'take'
end 'Sm3'

function takeB(consumes b Bx)
end 'takeB'

function eatMx(consumes p Mx)
	match consumes p 'x1'
		m0(x) then x.fin(1)
		m1(y) then takeB(y.clone())
	end 'x1'
end 'eatMx'

function main() returns ExitCode
	let k = spawn Sm3.create(0)
	try k.take(Mx.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(z) then eatMx(z)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p4-hb-to-iso -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-hb-to-iso` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Mp
	m0(x Rl)
	m1(y Bx)
end 'Mp'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm2
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(m Mp)
		match m 'x1'
			m0(x) then x.fin(1)
			m1(y) then self.keep = y
		end 'x1'
	end 'take'
end 'Sm2'

function takeMpI(consumes m Mp)
	match m 'x1'
		m0(x) then x.fin(1)
		m1(y) then y.n = 2
	end 'x1'
end 'takeMpI'

function main() returns ExitCode
	let k = spawn Sm2.create(0, keep: Bx.create(0))
	try k.take(Mp.m1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then takeMpI(q)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p4-hb-rec-to-iso -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-hb-rec-to-iso` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

service Sr
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(r RpL)
		r.fin(1)
	end 'take'

	export function takeI(consumes r RpL)
		r.fin(1)
	end 'takeI'
end 'Sr'

function takeRI(consumes r RpL)
	r.fin(1)
end 'takeRI'

function main() returns ExitCode
	let k = spawn Sr.create(0, keep: Bx.create(0))
	try k.take(RpL.create(Bx.create(1), code: 1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then takeRI(q)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p4-hb-fin -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-hb-fin` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type RpL
	var b as Bx
	var code as Num

	static function create(b Bx, code Num) returns Self
		return Self{b: b, code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'
end 'RpL'

service Sr
	var n as Num
	var keep as Bx

	static function create(n Num, consumes keep Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep}
	end 'create'

	export function take(r RpL)
		r.fin(1)
	end 'take'

	export function takeI(consumes r RpL)
		r.fin(1)
	end 'takeI'
end 'Sr'

function main() returns ExitCode
	let k = spawn Sr.create(0, keep: Bx.create(0))
	try k.take(RpL.create(Bx.create(1), code: 1)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin(2)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p4-hb-closed -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-hb-closed` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service Kx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes r Rl)
		r.fin(1)
	end 'take'

	export function plainOk() returns Num
		return 1
	end 'plainOk'
end 'Kx'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let k = spawn Kx.create(0)
	try k.take(Rl.create(1)) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then useI(q)
		end 'x2'
	end 'h1'
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r0-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r0-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(consumes r Rl)
		r.fin(1)
	end 'go'
end 'S'

function main() returns ExitCode
	let r = Rl.create(1)
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r0-isoparam -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r0-isoparam` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let r = Rl.create(1)
	useI(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r0-isodecl -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r0-isodecl` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function useI(consumes r Rl)
	r.fin(1)
end 'useI'

function main() returns ExitCode
	let r = Rl.create(1)
	let i = r as Rl
	useI(i)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r0-slot -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r0-slot` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

union Sh
	none
	held(r Rl)
end 'Sh'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function eatSh(consumes p Sh)
	match consumes p 'x1'
		none then break
		held(q) then q.fin(1)
	end 'x1'
end 'eatSh'

function main() returns ExitCode
	let r = Rl.create(1)
	let h = Sh.held(r)
	eatSh(h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r0-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r0-merge` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function main() returns ExitCode
	let r = Rl.create(1)
	// TODO: 'merge' region expressions are not supported in minimaxon
	let m = merge r
	m.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r1-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r1-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(consumes r Rl)
		r.fin(1)
	end 'go'
end 'S'

function main() returns ExitCode
	let r = Rl.create(1)
	_ = r.peek()
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-r2-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-r2-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(consumes r Rl)
		r.fin(1)
	end 'go'
end 'S'

function main() returns ExitCode
	let r = Rl.create(1)
	_ = r.peek()
	_ = r.peek()
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-lin-rl-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-lin-rl-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(consumes r Rl)
		r.fin(1)
	end 'go'
end 'S'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	var k = 2 as Num
	while k != 0 'w1'
		_ = r.peek()
		k = lg(0)
	end 'w1'
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h2'
		match consumes sendFailure 'x3'
			serviceStopped(q) then q.fin(1)
		end 'x3'
	end 'h2'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-c-plain-part-linear -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-plain-part-linear` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rq
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rq'

service Sx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(r Rq)
		r.fin(1)
	end 'take'
end 'Sx'

function main() returns ExitCode
	let r = Rq.create(Bx.create(1))
	_ = r.peek()
	_ = r.peek()
	let s = spawn Sx.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:46:13: 'r' crosses to the service it is sent to only as the whole of its region, and 'Rq' is not closed: 'Rq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa25-c-plain-part-linear-isoparam -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-plain-part-linear-isoparam` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rq
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rq'

function useRq(consumes r Rq)
	r.fin(1)
end 'useRq'

function main() returns ExitCode
	let r = Rq.create(Bx.create(1))
	_ = r.peek()
	_ = r.peek()
	useRq(r)
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:37:8: 'r' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa25-a-cond-linear-same -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-cond-linear-same` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = (r if lg(1) != 0 else r)
	c.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-linear-same-then-use -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-cond-linear-same-then-use` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = (r if lg(1) != 0 else r)
	c.fin(1)
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-cond-linear-two-vars -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-two-vars` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let q = Rl.create(2)
	let c = (r if lg(1) != 0 else q)
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:41:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa25-a-cond-linear-var-and-temp -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-var-and-temp` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = (r if lg(1) != 0 else Rl.create(2))
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:40:13: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa25-a-cond-linear-nested -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-cond-linear-nested` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(mutates self, c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = ((r if lg(0) != 0 else r) if lg(1) != 0 else r)
	c.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-linear-nested-two -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-nested-two` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let q = Rl.create(2)
	let c = ((r if lg(0) != 0 else r) if lg(1) != 0 else q)
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:41:36: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa25-c-kept-part-linear-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-kept-part-linear-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rq
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rq'

service SqL
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(r Rq)
		r.fin(1)
	end 'take'
end 'SqL'

function main() returns ExitCode
	let r = Rq.create(Bx.create(1))
	let kV = r.b
	_ = r.peek()
	let s = spawn SqL.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
		end 'x2'
	end 'h1'
	kV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:46:13: 'r' crosses to the service it is sent to only as the whole of its region, and 'Rq' is not closed: 'Rq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa25-c-kept-part-linear-isoparam -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-kept-part-linear-isoparam` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Rq
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return 1
	end 'peek'
end 'Rq'

function useRq(consumes r Rq)
	r.fin(1)
end 'useRq'

function main() returns ExitCode
	let r = Rq.create(Bx.create(1))
	let k = r.b
	_ = r.peek()
	useRq(r)
	k.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:37:8: 'r' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa25-a-cond-linear-temp-beside-nested -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-temp-beside-nested` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = (Rl.create(3) if lg(1) != 0 else (r if lg(1) != 0 else r))
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:40:24: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa25-a-cond-linear-temp-beside-nested-sent -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-temp-beside-nested-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'

	export function go(r Rl)
		r.fin(1)
	end 'go'
end 'S'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let s = spawn S.create(0)
	try s.go((Rl.create(3) if lg(1) != 0 else (r if lg(1) != 0 else r))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped(h) then h.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:57:25: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```

<!-- test: model-hand-fa25-a-cond-linear-nested-both-temps -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R-LIN-COND`; the compiler refuses it with E3223. Model program `a-cond-linear-nested-both-temps` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Sn
	ok
	notSent(r Rl)
end 'Sn'

type Rl
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
	function fin(destructs self, c Num)
	end 'fin'

	function peek() returns Num
		return self.code
	end 'peek'

	function set(c Num)
		self.code = c
	end 'set'

	function wrap(consumes self) returns Sn
		return Sn.notSent(self)
	end 'wrap'
end 'Rl'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let r = Rl.create(1)
	let c = ((Rl.create(3) if lg(1) != 0 else Rl.create(4)) if lg(1) != 0 else (r if lg(1) != 0 else r))
	c.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3223: <fragment>:40:58: this drops a linear value that was never consumed: call one of its finalizers (a `consuming self` method) on it, or move it into a call, a send or a `return`, on every path out of here, `throw`s and early `return`s included
```
