---
feature: model-linear
status: experimental
keywords: [ownership, destructor, noncopyable, linear]
category: semantics
---

# Linear values and finalizers

## Documentation

These cases pin what the compiler does with programs about linear types, finalizers and their hand-backs: a program it accepts runs and exits 0, and one it
refuses fails to compile with the diagnostics pinned. Each case's prose says what the compiler does and, where the earlier model's
verdict on the same program differs, which rule of `docs/DIFFERENCES.md` makes the two differ.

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

service S has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v-match-window` of redteamAD/t5.txt, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-finding-ad-v-match-window.maxon:33:20: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-finding-ad-v-match-window.maxon:39:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-finding-ad-v-match-window.maxon:48:16: this value is dropped when the statement ends, because nothing takes it, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-finding-ad-v-match-window.maxon:50:2: 'v' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service S has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-rec-list-drop-tail -->
The compiler refuses it with E3900 and E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `rec-list-drop-tail` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3900: specs/model-linear/model-finding-ae-rec-list-drop-tail.maxon:22:19: 'h' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-finding-ae-rec-list-drop-tail.maxon:27:11: this value is dropped when the statement ends, because nothing takes it, but 'Ll' cannot be dropped ('Ll' holds 'Rl' in the payload 'h' of its case 'cons'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-finding-ae-mutual-union-drop -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `mutual-union-drop` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3919: specs/model-linear/model-finding-ae-mutual-union-drop.maxon:32:11: this value is dropped when the statement ends, because nothing takes it, but 'A' cannot be dropped ('A' holds 'B' in the payload 'b' of its case 'a1'; 'B' holds 'Rl' in the payload 'r' of its case 'b1'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-finding-ae-union-method-plain -->
The compiler refuses it with E3064, where the earlier model refused it by `R-LIN-SELF`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `union-method-plain` of redteamAE/p11.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3064: specs/model-linear/model-finding-ae-union-method-plain.maxon:28:2: result of pure function 'Sn.isOk' must be used
error E3919: specs/model-linear/model-finding-ae-union-method-plain.maxon:29:2: 'u' still holds its value at this 'return', which drops it, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-SELF`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `linear-union-method-self-twice` of redteamAE/p23.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3900: specs/model-linear/model-finding-ae-linear-union-method-self-twice.maxon:11:20: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-finding-ae-linear-union-method-self-twice.maxon:30:2: 'u' still holds its value at this 'return', which drops it, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-finding-ae-record-method-linear-self-field-via-match -->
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
error E3102: specs/model-linear/model-finding-ae-record-method-linear-self-field-via-match.maxon:38:8: use of moved value 'u': its ownership moved to parameter 's'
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `iso-payload-drop` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3919: specs/model-linear/model-finding-ae-iso-payload-drop.maxon:25:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-finding-ae-iso-payload-two-matches -->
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
error E3102: specs/model-linear/model-finding-ae-iso-payload-two-matches.maxon:25:17: use of moved value 'u': its ownership moved to a 'match consumes'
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `iso-payload-return-nofin` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3900: specs/model-linear/model-finding-ae-iso-payload-return-nofin.maxon:22:23: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-finding-ae-iso-payload-return-nofin.maxon:27:6: this value is dropped by the discard, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-finding-ae-iso-payload-return-nofin.maxon:27:16: this value is dropped when the statement ends, because nothing takes it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-finding-ae-iso-payload-break -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `iso-payload-break` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3919: specs/model-linear/model-finding-ae-iso-payload-break.maxon:22:3: 'u' still holds its value when its scope ends, which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-finding-ae-iso-payload-break.maxon:25:14: 'u' still holds its value at this 'break', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
```

<!-- test: model-finding-ae-iso-payload-array-of-union -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `iso-payload-array-of-union` of redteamAE/p5.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E2013: specs/model-linear/model-finding-ae-iso-payload-array-of-union.maxon:23:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3919: specs/model-linear/model-finding-ae-iso-payload-array-of-union.maxon:24:2: 'xs' still holds its value at this 'return', which drops it, but 'Array with Sh' cannot be dropped ('Array with Sh' holds 'Sh' as its elements; 'Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: model-finding-ae-varpayload-iso-param-twice -->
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
error E3102: specs/model-linear/model-finding-ae-varpayload-iso-param-twice.maxon:33:17: use of moved value 'v': its ownership moved to a 'match consumes'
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
error E3102: specs/model-linear/model-finding-ae-varpayload-plain-param-twice.maxon:29:17: use of moved value 'v': its ownership moved to a 'match consumes'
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
	if Hold.create(0).n < 0 then panic("unreachable")
	let r = Rl.create(1)
	r.fin(1)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-array-linear-inferred -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `array-linear-inferred` of redteamAE/p9.txt, in capmodel `reggio/REPORTRTAE.txt`.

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
error E3919: specs/model-linear/model-finding-ae-array-linear-inferred.maxon:17:14: this value is dropped by the discard, but 'Array with Rl' cannot be dropped ('Array with Rl' holds 'Rl' as its elements; 'Rl' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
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

service Auth has stopPolicy Drain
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
			cancelled(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-m-peek-in-arg -->
The compiler refuses it with E3102, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-peek-in-arg` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
```maxoncstderr
error E3102: specs/model-linear/model-hand-ab-m-peek-in-arg.maxon:20:8: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: model-hand-ab-m-fin-arg-self -->
The compiler refuses it with E3102, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "No two names reach one place in a call". Model program `m-fin-arg-self` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3102: specs/model-linear/model-hand-ab-m-fin-arg-self.maxon:16:8: use of moved value 'q': its ownership moved to a destructor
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-fin-arg-other-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-m-fin-arg-other-dropped.maxon:32:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-m-fin-recv-moved-then-arg -->
The compiler refuses it with E3102, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-fin-recv-moved-then-arg` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
```maxoncstderr
error E3102: specs/model-linear/model-hand-ab-m-fin-recv-moved-then-arg.maxon:16:8: use of moved value 'q': its ownership moved to a destructor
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-return-self-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-m-return-self-dropped.maxon:20:8: this value is dropped by the discard, but 'Q' cannot be dropped ('Q' has a destructor); a 'Q' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3219, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `m-destruct-then-use-self` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Q
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
error E3219: specs/model-linear/model-hand-ab-m-destruct-then-use-self.maxon:13:7: unused local: 'ignored1' is bound and nothing reads it; delete it, or use it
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
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `m-self-moved-then-destruct` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
```exitcode
0
```

<!-- test: model-hand-ab-u-nested-union-dropped -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `u-nested-union-dropped` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-u-nested-union-dropped.maxon:34:2: 'o' still holds its value at this 'return', which drops it, but 'Outer' cannot be dropped ('Outer' holds 'Sent' in the payload 's' of its case 'a'; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-u-array-of-union -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `u-array-of-union` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-u-array-of-union.maxon:26:16: this value is dropped by the discard, but 'Array with Sent' cannot be dropped ('Array with Sent' holds 'Sent' as its elements; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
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
The compiler refuses it with E3064, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `u-union-method-drop` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3064: specs/model-linear/model-hand-ab-u-union-method-drop.maxon:29:2: result of pure function 'W.isFull' must be used
error E3919: specs/model-linear/model-hand-ab-u-union-method-drop.maxon:30:2: 'w' still holds its value at this 'return', which drops it, but 'W' cannot be dropped ('W' holds 'Resp' in the payload 'r' of its case 'full'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-u-match-in-loop-break -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `u-match-in-loop-break` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-u-match-in-loop-break.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-u-match-in-loop-break.maxon:30:3: 's' still holds its value when its scope ends, which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-u-match-in-loop-break.maxon:30:22: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-u-match-in-loop-break.maxon:33:17: 's' still holds its value at this 'break', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `u-match-scrut-expr-bare` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-u-match-scrut-expr-bare.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-u-match-scrut-expr-bare.maxon:28:8: this value is dropped when the statement ends, because nothing takes it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-u-match-scrut-expr-bare.maxon:28:19: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `u-match-param-drop` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-u-match-param-drop.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-u-match-param-drop.maxon:31:4: this value is dropped when the statement ends, because nothing takes it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-u-match-param-drop.maxon:31:15: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `u-union-two-payloads-one` of redteamAB.hand_ab1, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-u-union-two-payloads-one.maxon:27:19: 'a' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-u-union-two-payloads-one.maxon:29:2: 't' still holds its value at this 'return', which drops it, but 'Two' cannot be dropped ('Two' holds 'Resp' in the payload 'a' of its case 'both'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Auth has stopPolicy Drain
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
			cancelled(r) then r.fin(2)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handback-original-after -->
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

service Auth has stopPolicy Drain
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
			cancelled(b) then b.fin(3)
		end 'x2'
	end 'h1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ab-y-try-handback-original-after.maxon:43:2: use of moved value 'r': its ownership moved to parameter 'r'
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

service Auth has stopPolicy Drain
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
			cancelled(b) then b.fin(3)
		end 'x2'
	end 'h1'
	o.fin(1)
	a.stop()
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

service Auth has stopPolicy Drain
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
				cancelled(b) then b.fin(3)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-y-try-handback-loop-carried -->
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

service Auth has stopPolicy Drain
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
				cancelled(b) then b.fin(3)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ab-y-try-handback-loop-carried.maxon:43:15: use of moved value 'r': it was moved in an earlier iteration of this loop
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-isolated-union-drop` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-k-isolated-union-drop.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-k-isolated-union-drop.maxon:28:6: this value is dropped when the statement ends, because nothing takes it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-k-isolated-union-drop.maxon:28:17: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-min-temp-receiver -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `min-temp-receiver` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-min-temp-receiver.maxon:23:6: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-min-temp-field -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `min-temp-field` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-min-temp-field.maxon:19:11: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-min-discard-var -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `min-discard-var` of redteamAB.hand_ab10, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-min-discard-var.maxon:20:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-s-slot-param-var -->
The compiler refuses it with E3900, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s-slot-param-var` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-s-slot-param-var.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-s-slot-param-var.maxon:25:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-s-slot-param-var-after -->
The compiler refuses it with E3900, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s-slot-param-var-after` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-s-slot-param-var-after.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ab-s-slot-param-refill -->
The compiler refuses it with E3900, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s-slot-param-refill` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-s-slot-param-refill.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-s-slot-param-refill.maxon:25:2: this assignment drops the value that 'r' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-s-slot-param-refill.maxon:27:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-s-slot-param-two -->
The compiler refuses it with E3900, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s-slot-param-two` of redteamAB.hand_ab12, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-s-slot-param-two.maxon:19:2: 'a' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ab-s-slot-param-two.maxon:20:2: 'b' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3102: specs/model-linear/model-hand-ab-s-slot-param-two.maxon:25:13: 'r' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3919: specs/model-linear/model-hand-ab-s-slot-param-two.maxon:26:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-for-break-linear` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E2013: specs/model-linear/model-hand-ab-f-for-break-linear.maxon:30:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ab-f-for-break-linear.maxon:32:12: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-f-for-continue-linear -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-for-continue-linear` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E2013: specs/model-linear/model-hand-ab-f-for-continue-linear.maxon:30:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ab-f-for-continue-linear.maxon:32:12: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-f-for-outer-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `f-for-outer-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E2013: specs/model-linear/model-hand-ab-f-for-outer-consume.maxon:30:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3102: specs/model-linear/model-hand-ab-f-for-outer-consume.maxon:33:3: use of moved value 'r': it was moved in an earlier iteration of this loop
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
	var ran = false
	for _ in a 'f1'
		ran = true
	end 'f1'
	r.fin(1)
	if not ran then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-f-for-return-outer -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-for-return-outer` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E2013: specs/model-linear/model-hand-ab-f-for-return-outer.maxon:30:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ab-f-for-return-outer.maxon:33:3: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-f-while-two-iterations -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `f-while-two-iterations` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3102: specs/model-linear/model-hand-ab-f-while-two-iterations.maxon:27:4: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-var-refill-conditional -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `f-while-var-refill-conditional` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3102: specs/model-linear/model-hand-ab-f-while-var-refill-conditional.maxon:26:3: use of moved value 'r': it was moved in an earlier iteration of this loop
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-while-break-after-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-f-while-break-after-consume.maxon:22:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ab-f-while-break-before-consume -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `f-while-break-before-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3102: specs/model-linear/model-hand-ab-f-while-break-before-consume.maxon:25:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-f-while-cond-consume -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-while-cond-consume` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-f-while-cond-consume.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-f-while-cond-consume.maxon:28:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
	var ran = false
	while ckr(Resp.create(0)) != 0 'w1'
		ran = true
	end 'w1'
	if ran then return 1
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f-loop-continue-before-consume-else` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-f-loop-continue-before-consume-else.maxon:28:4: 'r' still holds its value at this 'continue', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-f-match-arm-in-loop-continue -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `f-match-arm-in-loop-continue` of redteamAB.hand_ab3, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-f-match-arm-in-loop-continue.maxon:28:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-f-match-arm-in-loop-continue.maxon:35:3: 's' still holds its value when its scope ends, which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-f-match-arm-in-loop-continue.maxon:35:22: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-f-match-arm-in-loop-continue.maxon:38:17: 's' still holds its value at this 'continue', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
			cancelled(b) then b.fin(1)
		end 'x2'
	end 'h1'
	try a.one(q) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(b) then b.fin(2)
			cancelled(b) then b.fin(2)
		end 'x4'
	end 'h3'
	a.stop()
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
			cancelled(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	a.stop()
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
			cancelled(b) then b.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
	a.stop()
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

service Sv has stopPolicy Drain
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
				cancelled(b) then b.fin(9)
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
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-reassign-after-move-in-branch -->
The compiler refuses it with E3919, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-reassign-after-move-in-branch` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-s-reassign-after-move-in-branch.maxon:24:2: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ab-s-reassign-after-move-in-branch.maxon:28:2: use of moved value 'r': its ownership moved to a destructor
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-consume-in-branch-refill-after` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-s-consume-in-branch-refill-after.maxon:25:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ab-s-conditional-move-then-assign -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-conditional-move-then-assign` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-s-conditional-move-then-assign.maxon:25:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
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
error E3102: specs/model-linear/model-hand-ab-s-two-vars-aliased-by-union.maxon:37:2: use of moved value 'r': its ownership moved to parameter 'r'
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
The compiler refuses it with E3919, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-shadow-in-nested-block-both-consumed-by-name` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-s-shadow-in-nested-block-both-consumed-by-name.maxon:28:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ab-s-shadow-in-nested-block-both-consumed-by-name.maxon:30:2: use of moved value 'r': its ownership moved to a destructor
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-two-scopes-same-name-sequence` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-s-two-scopes-same-name-sequence.maxon:28:12: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-r-temp-union-field -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `r-temp-union-field` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-r-temp-union-field.maxon:28:8: this value is dropped when the statement ends, because nothing takes it, but 'W' cannot be dropped ('W' holds 'Resp' in the payload 'r' of its case 'full'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-r-temp-as-arg-peek -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `r-temp-as-arg-peek` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-r-temp-as-arg-peek.maxon:23:14: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-r-return-self -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-SELF`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `r-return-self` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-r-return-self.maxon:14:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; 'Me2' cannot be copied ('Me2' has a destructor), so move the whole value instead of copying it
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-let-underscore-passR` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-let-underscore-passr.maxon:19:9: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-let-underscore-passr.maxon:24:6: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-d-let-underscore-passr.maxon:25:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-d-cond-var-fresh -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-cond-var-fresh` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-d-cond-var-fresh.maxon:20:11: 'a' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ab-d-two-args-same -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "No two names reach one place in a call". Model program `d-two-args-same` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-two-args-same.maxon:19:2: 'a' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ab-d-two-args-same.maxon:20:2: 'b' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-two-args-same.maxon:26:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-assign-from-other` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-d-assign-from-other.maxon:21:2: this assignment drops the value that 'r' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-d-assign-from-other-moved -->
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
error E3102: specs/model-linear/model-hand-ab-d-assign-from-other-moved.maxon:23:2: use of moved value 'q': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-let-alias-then-both -->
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
error E3102: specs/model-linear/model-hand-ab-d-let-alias-then-both.maxon:21:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ab-d-param-alias-callee -->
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
error E3102: specs/model-linear/model-hand-ab-d-param-alias-callee.maxon:37:16: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ab-d-iter-bind-loop-var -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `d-iter-bind-loop-var` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3102: specs/model-linear/model-hand-ab-d-iter-bind-loop-var.maxon:26:11: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ab-d-consume-in-cond-expr -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-consume-in-cond-expr` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-consume-in-cond-expr.maxon:19:9: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-consume-in-cond-expr.maxon:24:12: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-d-consume-in-cond-expr.maxon:25:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-d-cond-throw-arm-consume -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-cond-throw-arm-consume` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-cond-throw-arm-consume.maxon:23:9: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-cond-throw-arm-consume.maxon:28:7: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-d-cond-throw-arm-consume.maxon:29:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-d-cond-arm-moves-var -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-cond-arm-moves-var` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-cond-arm-moves-var.maxon:23:9: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-cond-arm-moves-var.maxon:28:7: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ab-d-cond-arm-moves-var-handled -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `d-cond-arm-moves-var-handled` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3900: specs/model-linear/model-hand-ab-d-cond-arm-moves-var-handled.maxon:19:9: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ab-d-cond-arm-moves-var-handled.maxon:23:2: 'r' still holds its value when its scope ends, which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ab-d-cond-arm-moves-var-handled.maxon:24:7: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Sfn has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Sfn'

function g(c Num)
	let r = Resp.create(0)
	let sfn = spawn Sfn.create(c)
	r.fin(1)
	sfn.stop()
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

service Sfn has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	r.fin(1)
	s.stop()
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
error E3102: specs/model-linear/model-hand-ab-fz-two-finalizers.maxon:19:2: use of moved value 'q': its ownership moved to a destructor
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
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `fz-finalizer-recursive-both` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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

<!-- test: model-hand-ab-fz-finalizer-fields-linear -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `fz-finalizer-fields-linear` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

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
error E3919: specs/model-linear/model-hand-ab-fz-finalizer-fields-linear.maxon:30:11: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

<!-- test: model-hand-ac-fin-return-before -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `fin-return-before` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
```exitcode
0
```

<!-- test: model-hand-ac-fin-loop-destruct -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `fin-loop-destruct` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
```

<!-- test: model-hand-ac-fin-use-after-destruct -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `fin-use-after-destruct` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Fz
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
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
The compiler refuses it with E3067, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A discard takes a value something made". Model program `fin-self-into-union-dropped` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3067: specs/model-linear/model-hand-ac-fin-self-into-union-dropped.maxon:17:3: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `fin-self-to-fn-nonconsuming` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-fin-self-to-fn-nonconsuming.maxon:11:11: 'self' still holds its value when its scope ends, which drops it, but 'Fz' cannot be dropped ('Fz' has a destructor); a 'Fz' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
				cancelled(q) then q.g()
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Hq has stopPolicy Drain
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
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-fin-self-send-drop-handler -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `fin-self-send-drop-handler` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
				serviceStopped or
				cancelled then break
			end 'x2'
		end 'h1'
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Hq has stopPolicy Drain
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
error E3966: specs/model-linear/model-hand-ac-fin-self-send-drop-handler.maxon:30:23: the parameter 't' of the message 'take' takes a 'Fz', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Fz'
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `fin-method-returns-self-dropped` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-fin-method-returns-self-dropped.maxon:20:8: this value is dropped by the discard, but 'Fz' cannot be dropped ('Fz' has a destructor); a 'Fz' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
	if t.pk() < 0 then panic("unreachable")
	if t.pk() < 0 then panic("unreachable")
	t.g()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-two-linear-two-names -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `hb-two-linear-two-names` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service H2 has stopPolicy Drain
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
			cancelled(q, _) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-two-linear-two-names.maxon:25:22: the parameter 'a' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes a Resp'
error E3966: specs/model-linear/model-hand-ac-hb-two-linear-two-names.maxon:25:30: the parameter 'b' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes b Resp'
error E3900: specs/model-linear/model-hand-ac-hb-two-linear-two-names.maxon:35:30: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-hb-two-linear-two-names.maxon:36:25: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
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

service H2 has stopPolicy Drain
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
			cancelled(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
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

service Hq has stopPolicy Drain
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
				cancelled(q) then q.fin(1)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-handler-breaks -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `hb-handler-breaks` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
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
				serviceStopped or
				cancelled then break
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-handler-breaks.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
```

<!-- test: model-hand-ac-hb-handler-returns -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `hb-handler-returns` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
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
			serviceStopped or
			cancelled then return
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
error E3966: specs/model-linear/model-hand-ac-hb-handler-returns.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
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

service Hq has stopPolicy Drain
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
			cancelled(q) then useS(q)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-union-arg-handler-drops -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `hb-union-arg-handler-drops` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-union-arg-handler-drops.maxon:30:24: the parameter 's' of the message 'takeS' takes a 'Sent', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Sent'
error E3900: specs/model-linear/model-hand-ac-hb-union-arg-handler-drops.maxon:39:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-hb-send-twice-same-var -->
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-send-twice-same-var.maxon:39:13: use of moved value 'r': its ownership moved to parameter 't'
```

<!-- test: model-hand-ac-hb-send-var-then-peek -->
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-send-var-then-peek.maxon:39:6: use of moved value 'r': its ownership moved to parameter 't'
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

service Hq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle)
		try a.take(Resp.create(0)) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.fin(1)
				cancelled(q) then q.fin(1)
			end 'x2'
		end 'h1'
	end 'go'
end 'Kq'

function main() returns ExitCode
	let a = spawn Hq.create(0)
	let k = spawn Kq.create(0)
	try k.go(a.handle) otherwise ignore
	k.stop()
	a.stop()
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

service Hq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle, consumes r Resp)
		try a.take(r) otherwise (sendFailure) 'h1'
			match consumes sendFailure 'x2'
				serviceStopped(q) then q.fin(1)
				cancelled(q) then q.fin(1)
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
			cancelled(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-forward-param-no-handler-consume -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `hb-forward-param-no-handler-consume` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(t Resp)
		t.fin(1)
	end 'take'
end 'Hq'

service Kq has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(a Hq.handle, r Resp)
		try a.take(r) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped or
				cancelled then break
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
			cancelled(_, q) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-forward-param-no-handler-consume.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
error E3966: specs/model-linear/model-hand-ac-hb-forward-param-no-handler-consume.maxon:37:34: the parameter 'r' of the message 'go' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3900: specs/model-linear/model-hand-ac-hb-forward-param-no-handler-consume.maxon:52:30: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-hb-forward-param-no-handler-consume.maxon:53:25: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-ub-while-cond-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-while-cond-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-while-cond-temp.maxon:28:8: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-union-nonlinear-from-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-union-nonlinear-from-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-union-nonlinear-from-temp.maxon:28:11: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-cond-cond-arms -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-cond-cond-arms` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-cond-cond-arms.maxon:23:13: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-send-operand-temp -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-send-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Pk has stopPolicy Drain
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
error E2013: specs/model-linear/model-hand-ac-ub-send-operand-temp.maxon:26:8: 'self.n' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ac-ub-send-operand-temp.maxon:36:10: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-await-operand-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-await-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Pk has stopPolicy Drain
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
error E3919: specs/model-linear/model-hand-ac-ub-await-operand-temp.maxon:36:20: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-spawn-operand-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-spawn-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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

service Pk has stopPolicy Drain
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
error E3919: specs/model-linear/model-hand-ac-ub-spawn-operand-temp.maxon:31:22: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-new-operand-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-new-operand-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-new-operand-temp.maxon:31:17: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-for-iterable-temp -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-for-iterable-temp` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-for-iterable-temp.maxon:27:7: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-ub-return-temp-receiver -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ub-return-temp-receiver` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-ub-return-temp-receiver.maxon:19:14: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `ub-array-of-linear` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E2013: specs/model-linear/model-hand-ac-ub-array-of-linear.maxon:22:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ac-ub-array-of-linear.maxon:23:2: 'a' still holds its value at this 'return', which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: model-hand-ac-ub-array-of-linear-union -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `ub-array-of-linear-union` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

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
error E2013: specs/model-linear/model-hand-ac-ub-array-of-linear-union.maxon:27:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ac-ub-array-of-linear-union.maxon:28:2: 'a' still holds its value at this 'return', which drops it, but 'Array with Sent' cannot be dropped ('Array with Sent' holds 'Sent' as its elements; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: model-hand-ac-wc-underscore-binding -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `wc-underscore-binding` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-underscore-binding.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-underscore-binding.maxon:28:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-wc-underscore-binding.maxon:33:2: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-underscore-binding-two -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `wc-underscore-binding-two` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-wc-underscore-binding-two.maxon:29:2: 'p' still holds its value at this 'return', which drops it, but 'Pair' cannot be dropped ('Pair' holds 'Resp' in the payload 'a' of its case 'both'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-underscore-handler -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `wc-underscore-handler` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq5 has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped or
			cancelled then break
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match sendFailure 'x6'
			serviceStopped or
			cancelled then break
		end 'x6'
	end 'h5'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-wc-underscore-handler.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
```

<!-- test: model-hand-ac-wc-underscore-let -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-underscore-let` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-wc-underscore-let.maxon:19:11: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-underscore-let-call -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-underscore-let-call` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-wc-underscore-let-call.maxon:23:6: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-underscore-let-iso-var -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-underscore-let-iso-var` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-wc-underscore-let-iso-var.maxon:20:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-underscore-let-union -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-underscore-let-union` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-underscore-let-union.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-underscore-let-union.maxon:28:6: this value is dropped by the discard, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-wc-underscore-let-union.maxon:28:17: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-match-arm-assign-scrutinee-var` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:28:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3186: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:31:19: 's' is borrowed by a binding of an enclosing match on 's'; 'Sent' cannot be copied ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor), so change it after the match
error E3919: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:31:19: this assignment drops the value that 's' holds, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:35:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-match-arm-assign-scrutinee-var.maxon:37:2: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-match-var-arm-refill-path -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-match-var-arm-refill-path` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:30:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:35:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:37:11: this assignment drops the value that 's' holds, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:38:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-match-var-arm-refill-path.maxon:41:2: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-match-on-param-union-linear-returned-dropped` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-match-on-param-union-linear-returned-dropped.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-wc-match-on-param-union-linear-returned-dropped.maxon:30:26: 'r' is borrowed, not owned, so it cannot be moved into the return value; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-wc-match-on-param-union-linear-returned-dropped.maxon:35:6: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-wc-match-on-param-union-linear-returned-dropped.maxon:35:13: this value is dropped when the statement ends, because nothing takes it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-wc-match-on-param-union-linear-returned-dropped.maxon:35:24: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-wc-return-in-arm-leaves-other-payload -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-return-in-arm-leaves-other-payload` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-wc-return-in-arm-leaves-other-payload.maxon:26:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-wc-return-in-arm-leaves-other-payload.maxon:33:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-wc-send-linear-without-handback -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-send-linear-without-handback` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq5 has stopPolicy Drain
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
error E3966: specs/model-linear/model-hand-ac-wc-send-linear-without-handback.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
error E3919: specs/model-linear/model-hand-ac-wc-send-linear-without-handback.maxon:32:2: this try drops the error it catches without naming it, but 'Hq5.take.sendError' cannot be dropped ('Hq5.take.sendError' holds 'Resp' in the payload 't' of its case 'serviceStopped'; 'Resp' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: model-hand-ac-wc-spawn-linear-arg -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `wc-spawn-linear-arg` of redteamAC.hand_ac11, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq6 has stopPolicy Drain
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
error E3919: specs/model-linear/model-hand-ac-wc-spawn-linear-arg.maxon:31:23: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Hq9 has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-li-use-then-fin -->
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
error E3102: specs/model-linear/model-hand-ac-li-use-then-fin.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-use-twice -->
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
error E3102: specs/model-linear/model-hand-ac-li-use-twice.maxon:25:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-useri-then-fin -->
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
error E3102: specs/model-linear/model-hand-ac-li-useri-then-fin.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-useri-twice -->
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
error E3102: specs/model-linear/model-hand-ac-li-useri-twice.maxon:25:9: use of moved value 'r': its ownership moved to parameter 'r'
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
error E3102: specs/model-linear/model-hand-ac-li-pass-then-fin.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-pass-bound-twice -->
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
error E3102: specs/model-linear/model-hand-ac-li-pass-bound-twice.maxon:25:17: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-peek-fin-then-fin -->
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
error E3102: specs/model-linear/model-hand-ac-li-peek-fin-then-fin.maxon:27:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-in-loop -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `li-in-loop` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-li-in-loop.maxon:23:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-li-in-loop.maxon:33:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-li-in-if -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `li-in-if` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-li-in-if.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-li-method-consume -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "No two names reach one place in a call". Model program `li-method-consume` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3102: specs/model-linear/model-hand-ac-li-method-consume.maxon:25:16: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-li-param-forward -->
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
error E3102: specs/model-linear/model-hand-ac-li-param-forward.maxon:24:2: use of moved value 'r': its ownership moved to parameter 'r'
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
error E3102: specs/model-linear/model-hand-ac-li-union-lend.maxon:37:8: use of moved value 's': its ownership moved to parameter 's'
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-iso-var-twice -->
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-var-twice.maxon:39:13: use of moved value 'r': its ownership moved to parameter 't'
```

<!-- test: model-hand-ac-hb-iso-var-use-after -->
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-var-use-after.maxon:39:6: use of moved value 'r': its ownership moved to parameter 't'
```

<!-- test: model-hand-ac-hb-iso-refill -->
The compiler refuses it with E3966, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `hb-iso-refill` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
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
			cancelled(q) then r = q
		end 'x2'
	end 'h1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-iso-refill.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
error E3919: specs/model-linear/model-hand-ac-hb-iso-refill.maxon:33:13: 'r' is moved into parameter 't' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3900: specs/model-linear/model-hand-ac-hb-iso-refill.maxon:35:31: 'q' is borrowed, not owned, so it cannot be moved into variable 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-hb-iso-refill.maxon:36:26: 'q' is borrowed, not owned, so it cannot be moved into variable 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3102: specs/model-linear/model-hand-ac-hb-iso-refill.maxon:39:2: use of moved value 'r': its ownership moved to parameter 't'
```

<!-- test: model-hand-ac-hb-iso-refill-no-use -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `hb-iso-refill-no-use` of redteamAC.hand_ac2, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq has stopPolicy Drain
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
			cancelled(q) then r = q
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-hb-iso-refill-no-use.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
error E3919: specs/model-linear/model-hand-ac-hb-iso-refill-no-use.maxon:33:13: 'r' is moved into parameter 't' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3900: specs/model-linear/model-hand-ac-hb-iso-refill-no-use.maxon:35:31: 'q' is borrowed, not owned, so it cannot be moved into variable 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-hb-iso-refill-no-use.maxon:36:26: 'q' is borrowed, not owned, so it cannot be moved into variable 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-hb-iso-loop-refill -->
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

service Hq has stopPolicy Drain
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
				cancelled(q) then r = q
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-loop-refill.maxon:39:14: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-hb-iso-loop-refill-final -->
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

service Hq has stopPolicy Drain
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
				cancelled(q) then r = q
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	r.fin(1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-loop-refill-final.maxon:39:14: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-hb-iso-handler-consume-then-sender-consume -->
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

service Hq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-handler-consume-then-sender-consume.maxon:39:2: use of moved value 'r': its ownership moved to parameter 't'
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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hb-iso-handler-shadow-then-use -->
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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-hb-iso-handler-shadow-then-use.maxon:39:2: use of moved value 'r': its ownership moved to parameter 't'
```

<!-- test: model-hand-ac-min-h1-loop -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `min-h1-loop` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-min-h1-loop.maxon:19:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-min-h1-call-result -->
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
error E3102: specs/model-linear/model-hand-ac-min-h1-call-result.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-min-h1-behaviour -->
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

service Kq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-min-h1-behaviour.maxon:27:3: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-min-h1-finalizer -->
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
error E3102: specs/model-linear/model-hand-ac-min-h1-finalizer.maxon:27:3: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-min-h1-recursion -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `min-h1-recursion` of redteamAC.hand_ac20, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-min-h1-recursion.maxon:22:3: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-min-h1-control-plain -->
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
error E3102: specs/model-linear/model-hand-ac-min-h1-control-plain.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-min-h1-control-iso-param -->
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
error E3102: specs/model-linear/model-hand-ac-min-h1-control-iso-param.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-call-result-iso -->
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
error E3102: specs/model-linear/model-hand-ac-ld-call-result-iso.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-method-arg -->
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
error E3102: specs/model-linear/model-hand-ac-ld-method-arg.maxon:51:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-method-arg2 -->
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
error E3102: specs/model-linear/model-hand-ac-ld-method-arg2.maxon:51:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-method-wrap-union -->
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
error E3102: specs/model-linear/model-hand-ac-ld-method-wrap-union.maxon:59:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-wrap-fn-union -->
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
error E3102: specs/model-linear/model-hand-ac-ld-wrap-fn-union.maxon:38:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-wrap-fn-union-twice -->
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
error E3102: specs/model-linear/model-hand-ac-ld-wrap-fn-union-twice.maxon:37:16: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-union-var -->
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
error E3102: specs/model-linear/model-hand-ac-ld-union-var.maxon:37:8: use of moved value 's': its ownership moved to parameter 's'
```

<!-- test: model-hand-ac-ld-union-var-match-after -->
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
error E3102: specs/model-linear/model-hand-ac-ld-union-var-match-after.maxon:37:17: use of moved value 's': its ownership moved to parameter 's'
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
error E3102: specs/model-linear/model-hand-ac-ld-in-if-lent-else-fin-after.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-param-forward-twice -->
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
error E3102: specs/model-linear/model-hand-ac-ld-param-forward-twice.maxon:24:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-behaviour-param-twice -->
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

service Kq has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-ld-behaviour-param-twice.maxon:27:8: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ld-for-array-lend -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `ld-for-array-lend` of redteamAC.hand_ac3, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-ld-for-array-lend.maxon:29:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ac-ld-for-array-lend.maxon:34:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
```

<!-- test: model-hand-ac-sm-behaviour-self-method -->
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

service Kb has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-self-method.maxon:31:3: use of moved value 'r': its ownership moved to parameter 'r'
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-self-method.maxon:40:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-sm-behaviour-self-method-once -->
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

service Kb has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-self-method-once.maxon:31:3: use of moved value 'r': its ownership moved to parameter 'r'
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-self-method-once.maxon:40:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-sm-behaviour-use-then-peek -->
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

service Kb has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-use-then-peek.maxon:31:3: use of moved value 'r': its ownership moved to parameter 'r'
error E3102: specs/model-linear/model-hand-ac-sm-behaviour-use-then-peek.maxon:40:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-sm-main-var-iso-fn-result -->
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
error E3102: specs/model-linear/model-hand-ac-sm-main-var-iso-fn-result.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `cond-fresh-and-var` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-cond-fresh-and-var.maxon:24:11: 'a' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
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
The compiler refuses it with E3006, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A name is bound once in a scope". Model program `sh-same-scope-rebind` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3006: specs/model-linear/model-hand-ac-sh-same-scope-rebind.maxon:20:2: 'r' is declared twice in this scope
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `sh-match-payload-shadow-outer-moved-inside` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-sh-match-payload-shadow-outer-moved-inside.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-sh-match-payload-shadow-outer-moved-inside.maxon:29:8: this value is dropped when the statement ends, because nothing takes it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-sh-match-payload-shadow-outer-moved-inside.maxon:29:19: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-sh-match-payload-shadow-outer-moved-inside.maxon:30:11: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3900: specs/model-linear/model-hand-ac-sh-match-payload-shadow-outer-moved-inside.maxon:31:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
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

service Hq2 has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-sh-handler-name-shadow-live-outer-dropped -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `sh-handler-name-shadow-live-outer-dropped` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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

service Hq2 has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ac-sh-handler-name-shadow-live-outer-dropped.maxon:25:23: the parameter 't' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Resp'
error E3900: specs/model-linear/model-hand-ac-sh-handler-name-shadow-live-outer-dropped.maxon:35:27: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ac-sh-handler-name-shadow-live-outer-dropped.maxon:36:22: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-sh-loop-body-continue -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `sh-loop-body-continue` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-sh-loop-body-continue.maxon:28:4: 'r' still holds its value at this 'continue', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `sh-param-shadow-let` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-sh-param-shadow-let.maxon:24:9: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `un-two-linear-payloads-one-consumed` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-un-two-linear-payloads-one-consumed.maxon:26:19: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-un-two-linear-payloads-one-consumed.maxon:31:15: this value is dropped when the statement ends, because nothing takes it, but 'Pair' cannot be dropped ('Pair' holds 'Resp' in the payload 'a' of its case 'both'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `un-nested-wrap-arm-ignores` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-un-nested-wrap-arm-ignores.maxon:29:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ac-un-nested-wrap-arm-ignores.maxon:40:13: this value is dropped when the statement ends, because nothing takes it, but 'Outer' cannot be dropped ('Outer' holds 'Sent' in the payload 's' of its case 'o'; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ac-un-nested-wrap-arm-ignores.maxon:40:26: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ac-un-match-twice-same-var -->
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
error E3102: specs/model-linear/model-hand-ac-un-match-twice-same-var.maxon:33:17: use of moved value 's': its ownership moved to a 'match consumes'
```

<!-- test: model-hand-ac-ul-union-literal-plain -->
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
error E3102: specs/model-linear/model-hand-ac-ul-union-literal-plain.maxon:33:2: use of moved value 'r': its ownership moved to field 'r'
```

<!-- test: model-hand-ac-ul-iso-let-copy -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-let-copy.maxon:21:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ac-ul-iso-return-then-use -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-return-then-use.maxon:21:9: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: model-hand-ac-ul-iso-iso-param-conversion -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-iso-param-conversion.maxon:29:7: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ul-iso-plain-then-iso-param -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-plain-then-iso-param.maxon:29:9: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ul-iso-peek-in-fn-after -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-peek-in-fn-after.maxon:25:10: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ul-iso-handback-after-lend -->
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

service Hq3 has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ac-ul-iso-handback-after-lend.maxon:38:13: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ul-iso-then-return -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-then-return.maxon:25:9: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-ul-iso-lend-in-while-cond -->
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
error E3102: specs/model-linear/model-hand-ac-ul-iso-lend-in-while-cond.maxon:25:18: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-gh-loopbrk-then-drop -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `gh-loopbrk-then-drop` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-gh-loopbrk-then-drop.maxon:26:11: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `rec-mutual-plain` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3900: specs/model-linear/model-hand-ac-rec-mutual-plain.maxon:22:3: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ac-rec-self-plain -->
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
error E3102: specs/model-linear/model-hand-ac-rec-self-plain.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-rec-self-iso -->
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
error E3102: specs/model-linear/model-hand-ac-rec-self-iso.maxon:29:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-rec-chain-plain -->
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
error E3102: specs/model-linear/model-hand-ac-rec-chain-plain.maxon:37:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-rec-chain-iso -->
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
error E3102: specs/model-linear/model-hand-ac-rec-chain-iso.maxon:37:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-rec-forward-ref -->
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
error E3102: specs/model-linear/model-hand-ac-rec-forward-ref.maxon:20:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ac-lp-break-skips-refill -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `lp-break-skips-refill` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-lp-break-skips-refill.maxon:26:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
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
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `lp-zero-iter-for` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3102: specs/model-linear/model-hand-ac-lp-zero-iter-for.maxon:24:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-lp-while-false-consumes -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `lp-while-false-consumes` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3102: specs/model-linear/model-hand-ac-lp-while-false-consumes.maxon:21:3: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ac-lp-while-true-consumes-break -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `lp-while-true-consumes-break` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-lp-while-true-consumes-break.maxon:21:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ac-lp-while-true-consume-after -->
The compiler refuses it with E3919, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `lp-while-true-consume-after` of redteamAC.hand_ac8, in capmodel `reggio/REPORTRTAC.txt`.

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
error E3919: specs/model-linear/model-hand-ac-lp-while-true-consume-after.maxon:21:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ac-lp-while-true-consume-after.maxon:24:2: use of moved value 'r': its ownership moved to a destructor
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

service Hq4 has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x6'
	end 'h5'
	a.stop()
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

service Hq4 has stopPolicy Drain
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
			cancelled(q) then useR(q)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(1)) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then useR(q)
			cancelled(q) then useR(q)
		end 'x4'
	end 'h3'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then useR(q)
			cancelled(q) then useR(q)
		end 'x6'
	end 'h5'
	a.stop()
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

service Hu has stopPolicy Drain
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
			cancelled(q) then useS(q)
		end 'x2'
	end 'h1'
	try a.takeS(giveS(Resp.create(1))) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then useS(q)
			cancelled(q) then useS(q)
		end 'x4'
	end 'h3'
	try a.takeS(giveS(Resp.create(2))) otherwise (sendFailure) 'h5'
		match consumes sendFailure 'x6'
			serviceStopped(q) then useS(q)
			cancelled(q) then useS(q)
		end 'x6'
	end 'h5'
	a.stop()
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `n-wrap-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-n-wrap-drop.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-n-wrap-drop.maxon:41:6: this value is dropped by the discard, but 'Wrap' cannot be dropped ('Wrap' holds 'Sent' in the payload 's' of its case 'w1'; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-n-wrap-twice -->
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
error E3102: specs/model-linear/model-hand-ad-n-wrap-twice.maxon:57:7: use of moved value 'w': its ownership moved to parameter 'w'
```

<!-- test: model-hand-ad-n-wrap-match-leak-payload -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `n-wrap-match-leak-payload` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-n-wrap-match-leak-payload.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-n-wrap-match-leak-payload.maxon:46:2: 'w' still holds its value at this 'return', which drops it, but 'Wrap' cannot be dropped ('Wrap' holds 'Sent' in the payload 's' of its case 'w1'; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-n-wrap-match-s-and-w -->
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
error E3102: specs/model-linear/model-hand-ad-n-wrap-match-s-and-w.maxon:60:7: use of moved value 'w': its ownership moved to a 'match consumes'
```

<!-- test: model-hand-ad-n-two-pair -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `n-two-pair` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-n-two-pair.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ad-n-two-pair.maxon:35:19: 'a' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-n-two-pair.maxon:37:2: 't' still holds its value at this 'return', which drops it, but 'Two' cannot be dropped ('Two' holds 'Resp' in the payload 'a' of its case 'pair'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-c-break-drop -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-break-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-break-drop.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-break-drop.maxon:31:4: 'r' still holds its value at this 'break', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-c-continue-drop -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-continue-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-continue-drop.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-continue-drop.maxon:32:4: 'r' still holds its value at this 'continue', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-c-return-in-loop -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-return-in-loop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-return-in-loop.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-return-in-loop.maxon:31:4: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `c-loop-consume-outer` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-loop-consume-outer.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3102: specs/model-linear/model-hand-ad-c-loop-consume-outer.maxon:30:3: use of moved value 'r': it was moved in an earlier iteration of this loop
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-loop-refill-break-before` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-loop-refill-break-before.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-loop-refill-break-before.maxon:30:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ad-c-loop-refill-break-after-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-loop-refill-break-after-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-loop-refill-break-after-consume.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-loop-refill-break-after-consume.maxon:30:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ad-c-loop-refill-break-after-consume.maxon:37:2: use of moved value 'r': its ownership moved to a destructor
```

<!-- test: model-hand-ad-c-loop-refill-cond -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-loop-refill-cond` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-loop-refill-cond.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-loop-refill-cond.maxon:28:2: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ad-c-loop-refill-cond.maxon:32:2: use of moved value 'r': its ownership moved to a destructor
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-if-one-arm` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-if-one-arm.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-if-one-arm.maxon:29:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ad-c-nested-if -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-nested-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-nested-if.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-c-nested-if.maxon:36:4: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ad-c-while-cond-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-while-cond-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-while-cond-consume.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ad-c-while-cond-consume.maxon:27:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-c-while-cond-consume.maxon:36:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-c-while-cond-consume-once -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-while-cond-consume-once` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-while-cond-consume-once.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ad-c-while-cond-consume-once.maxon:27:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-c-while-cond-consume-once.maxon:40:2: 'r' still holds its value at this 'return', which drops it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-c-if-cond-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `c-if-cond-consume` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-c-if-cond-consume.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ad-c-if-cond-consume.maxon:27:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-shadow-drop-inner` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-shadow-drop-inner.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-s-shadow-drop-inner.maxon:29:12: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-s-overwrite -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-overwrite` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-overwrite.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-s-overwrite.maxon:28:2: this assignment drops the value that 'r' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-overwrite-in-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-overwrite-in-if.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-s-overwrite-in-if.maxon:29:3: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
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
error E3102: specs/model-linear/model-hand-ad-s-let-from-var.maxon:30:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-s-alias-in-if -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-alias-in-if` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-alias-in-if.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-s-alias-in-if.maxon:29:11: 'r' is moved into variable 'a' here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3102: specs/model-linear/model-hand-ad-s-alias-in-if.maxon:32:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-s-alias-in-loop -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s-alias-in-loop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-alias-in-loop.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3102: specs/model-linear/model-hand-ad-s-alias-in-loop.maxon:30:11: use of moved value 'r': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ad-s-assign-alias -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s-assign-alias` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-s-assign-alias.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-s-assign-alias.maxon:29:2: this assignment drops the value that 'a' holds, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3102: specs/model-linear/model-hand-ad-s-assign-alias.maxon:31:2: use of moved value 'r': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-w-one-call-open-consume -->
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
error E3102: specs/model-linear/model-hand-ad-w-one-call-open-consume.maxon:29:2: use of moved value 'r': its ownership moved to a destructor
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o-cond-new-drop` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-o-cond-new-drop.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-o-cond-new-drop.maxon:27:22: this value is dropped by the discard, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-o-cond-var-fresh -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o-cond-var-fresh` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-o-cond-var-fresh.maxon:18:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ad-o-cond-var-fresh.maxon:28:11: 'a' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-ad-o-iter-array -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `o-iter-array` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E2013: specs/model-linear/model-hand-ad-o-iter-array.maxon:25:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ad-o-iter-array.maxon:34:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ad-o-iter-array.maxon:39:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ad-o-iter-array.maxon:39:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-o-iter-array.maxon:40:2: 'xs' still holds its value at this 'return', which drops it, but 'Array with Sent' cannot be dropped ('Array with Sent' holds 'Sent' as its elements; 'Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: model-hand-ad-o-record-method-returns-self -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-SELF`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `o-record-method-returns-self` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-o-record-method-returns-self.maxon:12:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; 'Rs' cannot be copied ('Rs' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ad-o-record-method-passes-self -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-SELF`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `o-record-method-passes-self` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-o-record-method-passes-self.maxon:19:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rs' cannot be copied ('Rs' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ad-o-consuming-method-passes-self-twice -->
The compiler refuses it with E3919, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o-consuming-method-passes-self-twice` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3919: specs/model-linear/model-hand-ad-o-consuming-method-passes-self-twice.maxon:11:11: 'self' still holds its value when its scope ends, which drops it, but 'Rs' cannot be dropped ('Rs' has a destructor); a 'Rs' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-ad-o-consuming-method-passes-self-twice.maxon:20:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rs' cannot be copied ('Rs' has a destructor), so move the whole value instead of copying it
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
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o-consuming-method-self-destruct-after-pass` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-o-consuming-method-self-destruct-after-pass.maxon:19:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rs' cannot be copied ('Rs' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ad-o-consuming-method-while -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `o-consuming-method-while` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
```

<!-- test: model-hand-ad-o-consuming-method-field-write-after -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `o-consuming-method-field-write-after` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
```

<!-- test: model-hand-ad-o-consuming-method-read-after-destruct -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `o-consuming-method-read-after-destruct` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Rs
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
```

<!-- test: model-hand-ad-o-consuming-method-peek-after-destruct -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A destructor ends its receiver when it returns". Model program `o-consuming-method-peek-after-destruct` of redteamAD.hand_ad1, in capmodel `reggio/REPORTRTAD.txt`.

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

	// TODO: language difference: a destructor ends its receiver when it returns, and no `destruct self` statement ends it sooner (docs/DIFFERENCES.md: A destructor ends its receiver when it returns)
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
```exitcode
0
```

<!-- test: model-hand-ad-n-handler-shadows-outer -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `n-handler-shadows-outer` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	try a.take(Resp.create(2)) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(r) then r.fin(1)
			cancelled(r) then r.fin(1)
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```maxoncstderr
error E3966: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:30:23: the parameter 'r' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:34:22: the parameter 'r' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:34:30: the parameter 's' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Resp'
error E3966: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:39:29: the parameter 'r' of the message 'mix' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:43:24: the parameter 's' of the message 'takeS' takes a 'Sent', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Sent'
error E3900: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:51:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:60:27: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:61:22: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:66:27: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ad-n-handler-shadows-outer.maxon:67:22: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	a.stop()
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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-n-handler-name-is-sent-var-use-after -->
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

service Hq has stopPolicy Drain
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
			cancelled(r) then r.fin(1)
		end 'x2'
	end 'h1'
	r.fin(2)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ad-n-handler-name-is-sent-var-use-after.maxon:64:2: use of moved value 'r': its ownership moved to parameter 'r'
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

service Hq has stopPolicy Drain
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
			cancelled(_, q, _) then q.fin(1)
		end 'x2'
	end 'h1'
	a.stop()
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
error E3102: specs/model-linear/model-hand-ad-n-arm-name-is-scrutinee-after.maxon:40:7: use of moved value 's': its ownership moved to a 'match consumes'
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
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `n-arm-name-is-outer-linear-drop` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-drop.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-drop.maxon:29:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-drop.maxon:35:2: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-n-arm-name-is-outer-linear-use-outer -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `n-arm-name-is-outer-linear-use-outer` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-use-outer.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-use-outer.maxon:29:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-use-outer.maxon:31:11: 'r' is moved into a destructor here on one path only, so the other path would drop it, but 'Resp' cannot be dropped; move it on every path, or end it on every path
error E3900: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-use-outer.maxon:32:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-n-arm-name-is-outer-linear-use-outer.maxon:34:2: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ad-j-break-in-arm -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `j-break-in-arm` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-j-break-in-arm.maxon:28:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-j-break-in-arm.maxon:34:3: 's' still holds its value when its scope ends, which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-j-break-in-arm.maxon:34:22: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-j-break-in-arm.maxon:37:17: 's' still holds its value at this 'break', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
```

<!-- test: model-hand-ad-j-return-in-arm -->
The compiler refuses it with E3900, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `j-return-in-arm` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-j-return-in-arm.maxon:24:22: 'r' is borrowed, not owned, so it cannot be moved into field 'r'; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-j-return-in-arm.maxon:28:2: 's' still holds its value when its scope ends, which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-j-return-in-arm.maxon:28:21: this value is dropped when the statement ends, because nothing takes it, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ad-j-return-in-arm.maxon:31:16: 's' still holds its value at this 'return', which drops it, but 'Sent' cannot be dropped ('Sent' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
```

<!-- test: model-hand-ad-j-handler-return -->
The compiler refuses it with E3966, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "Services". Model program `j-handler-return` of redteamAD.hand_ad4, in capmodel `reggio/REPORTRTAD.txt`.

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

service Hq has stopPolicy Drain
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
			serviceStopped or
			cancelled then return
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
error E3966: specs/model-linear/model-hand-ad-j-handler-return.maxon:30:23: the parameter 'r' of the message 'take' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-j-handler-return.maxon:34:22: the parameter 'r' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-j-handler-return.maxon:34:30: the parameter 's' of the message 'two' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Resp'
error E3966: specs/model-linear/model-hand-ad-j-handler-return.maxon:39:29: the parameter 'r' of the message 'mix' takes a 'Resp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Resp'
error E3966: specs/model-linear/model-hand-ad-j-handler-return.maxon:43:24: the parameter 's' of the message 'takeS' takes a 'Sent', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Sent'
error E3900: specs/model-linear/model-hand-ad-j-handler-return.maxon:51:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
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

service Hq has stopPolicy Drain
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
				cancelled(q) then q.fin(1)
			end 'x3'
		end 'h2'
		r = Resp.create(1)
		i = lg(0)
	end 'w1'
	r.fin(1)
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-j-handler-in-loop-no-refill -->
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

service Hq has stopPolicy Drain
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
				cancelled(q) then q.fin(1)
			end 'x3'
		end 'h2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-ad-j-handler-in-loop-no-refill.maxon:64:14: use of moved value 'r': it was moved in an earlier iteration of this loop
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

service Hq has stopPolicy Drain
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
				cancelled(q) then q.fin(1)
			end 'x3'
		end 'h2'
		r = Resp.create(5)
		i = lg(0)
	end 'w1'
	r.fin(1)
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper -->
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper.maxon:25:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ad-k-forward-keeper-chain -->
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper-chain.maxon:33:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ad-k-forward-keeper-mutual -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-forward-keeper-mutual` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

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
error E3900: specs/model-linear/model-hand-ad-k-forward-keeper-mutual.maxon:26:3: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ad-k-forward-keeper-self -->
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper-self.maxon:33:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ad-k-forward-keeper-self-no-keep -->
The compiler accepts it and the program exits 0, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `k-forward-keeper-self-no-keep` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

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
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper-through-method -->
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper-through-method.maxon:43:2: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-ad-k-forward-keeper-in-spawn -->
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

service Kf has stopPolicy Drain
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper-in-spawn.maxon:30:2: use of moved value 'r': its ownership moved to parameter 'r'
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
	if Hh.create(0).n < 0 then panic("unreachable")
	useR(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-forward-keeper-union-fn -->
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
error E3102: specs/model-linear/model-hand-ad-k-forward-keeper-union-fn.maxon:33:9: use of moved value 's': its ownership moved to parameter 's'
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
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-forward-keeper-union-fn-peek` of redteamAD.hand_ad7, in capmodel `reggio/REPORTRTAD.txt`.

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
```maxoncstderr
error E3900: specs/model-linear/model-hand-ad-k-forward-keeper-union-fn-peek.maxon:26:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Resp' cannot be copied ('Resp' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ad-k-forward-keeper-union-fn-peek.maxon:34:2: 's' still holds its value at this 'return', which drops it, but 'Sn' cannot be dropped ('Sn' holds 'Resp' in the payload 'r' of its case 'notSent'; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `b1-byref-union-param` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-b1-byref-union-param.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-b1-byref-union-param.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-af-b1-byref-union-param.maxon:48:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-b1-byref-union-param.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-b2-byref-union-param-once -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `b2-byref-union-param-once` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-b2-byref-union-param-once.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-b2-byref-union-param-once.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-b2-byref-union-param-once.maxon:46:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-b3-byref-union-param-refilled -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `b3-byref-union-param-refilled` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-b3-byref-union-param-refilled.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-b3-byref-union-param-refilled.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-b3-byref-union-param-refilled.maxon:46:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-af-b3-byref-union-param-refilled.maxon:48:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-r1-record-field-union-match -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `r1-record-field-union-match` of redteamAF.hand_af1, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-r1-record-field-union-match.maxon:32:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-r1-record-field-union-match.maxon:44:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'Uq' cannot be copied ('Uq' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-r1-record-field-union-match.maxon:49:23: this value is dropped when the statement ends, because nothing takes it, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-af-r1-record-field-union-match.maxon:52:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-r1-record-field-union-match.maxon:54:2: 'k' still holds its value at this 'return', which drops it, but 'Pk' cannot be dropped ('Pk' holds 'Uq' in its field 'u'; 'Uq' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service S has stopPolicy Drain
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
				cancelled(z) then z.fin(2)
			end 'x3'
		end 'h2'
	end 'i1'
	q.fin(2)
	k.stop()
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

<!-- test: model-hand-af-l1-continue-after-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `l1-continue-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l1-continue-after-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l1-continue-after-consume.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l1-continue-after-consume.maxon:51:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l2-conditional-continue-after-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `l2-conditional-continue-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l2-conditional-continue-after-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l2-conditional-continue-after-consume.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l2-conditional-continue-after-consume.maxon:53:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l3-break-after-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l3-break-after-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l3-break-after-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l3-break-after-consume.maxon:42:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l3-break-after-consume.maxon:46:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l4-continue-before-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l4-continue-before-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l4-continue-before-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l4-continue-before-consume.maxon:49:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l4-continue-before-consume.maxon:53:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l5-continue-skips-consume-then-consume-after-loop -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l5-continue-skips-consume-then-consume-after-loop` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l5-continue-skips-consume-then-consume-after-loop.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l5-continue-skips-consume-then-consume-after-loop.maxon:50:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-af-l5-continue-skips-consume-then-consume-after-loop.maxon:56:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l5-continue-skips-consume-then-consume-after-loop.maxon:58:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l7-refill-only-on-one-path` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l7-refill-only-on-one-path.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l7-refill-only-on-one-path.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l7-refill-only-on-one-path.maxon:49:4: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-af-l7-refill-only-on-one-path.maxon:54:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l8-refill-only-on-one-path-then-use -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l8-refill-only-on-one-path-then-use` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l8-refill-only-on-one-path-then-use.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-l8-refill-only-on-one-path-then-use.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l8-refill-only-on-one-path-then-use.maxon:49:4: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-af-l8-refill-only-on-one-path-then-use.maxon:56:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l8-refill-only-on-one-path-then-use.maxon:58:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l11-for-break -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l11-for-break` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l11-for-break.maxon:30:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/model-linear/model-hand-af-l11-for-break.maxon:41:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-linear/model-hand-af-l11-for-break.maxon:42:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3900: specs/model-linear/model-hand-af-l11-for-break.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l11-for-break.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-l12-for-continue-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `l12-for-continue-consume` of redteamAF.hand_af22, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-l12-for-continue-consume.maxon:30:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/model-linear/model-hand-af-l12-for-continue-consume.maxon:41:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-linear/model-hand-af-l12-for-continue-consume.maxon:42:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3900: specs/model-linear/model-hand-af-l12-for-continue-consume.maxon:46:17: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-l12-for-continue-consume.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `s8-binder-shadows-param` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-s8-binder-shadows-param.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-af-s8-binder-shadows-param.maxon:36:12: 'q' still holds its value when its scope ends, which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-af-s8-binder-shadows-param.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-s8-binder-shadows-param.maxon:44:24: this value is dropped when the statement ends, because nothing takes it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `s15-plain-payload-binder-shadow` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-s15-plain-payload-binder-shadow.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-s15-plain-payload-binder-shadow.maxon:48:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-af-s15-plain-payload-binder-shadow.maxon:49:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-linear/model-hand-af-s15-plain-payload-binder-shadow.maxon:51:2: 'y.n' cannot be changed because 'y' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-af-s15-plain-payload-binder-shadow.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-p1-plain-mixed-in-fn -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p1-plain-mixed-in-fn` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-p1-plain-mixed-in-fn.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-p1-plain-mixed-in-fn.maxon:46:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-af-p1-plain-mixed-in-fn.maxon:47:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-af-p1-plain-mixed-in-fn.maxon:54:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-p4-plain-mixed-share-payload -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p4-plain-mixed-share-payload` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-p4-plain-mixed-share-payload.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-p4-plain-mixed-share-payload.maxon:48:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-af-p4-plain-mixed-share-payload.maxon:49:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-linear/model-hand-af-p4-plain-mixed-share-payload.maxon:51:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-linear/model-hand-af-p4-plain-mixed-share-payload.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p6-plain-mixed-readonly-payload-in-union-from-param` of redteamAF.hand_af3, in capmodel `reggio/REPORTRTAF.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param.maxon:45:15: 'b' is borrowed, not owned, so it cannot be moved into field 'y'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-linear/model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param.maxon:50:8: this value is dropped when the statement ends, because nothing takes it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param.maxon:51:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-af-p6-plain-mixed-readonly-payload-in-union-from-param.maxon:52:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-af-p8-plain-mixed-immutable-payload-field -->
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
error E3197: specs/model-linear/model-hand-af-p8-plain-mixed-immutable-payload-field.maxon:45:16: the consumes parameter 'y' of 'Mq.m1' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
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

<!-- test: model-hand-af-w11-mixed-nonlinear-moved-to-send -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `w11-mixed-nonlinear-moved-to-send` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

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

service Bk has stopPolicy Drain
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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-w11-mixed-nonlinear-moved-to-send.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/model-linear/model-hand-af-w11-mixed-nonlinear-moved-to-send.maxon:52:3: 'b.n' cannot be changed because 'b' is a 'consumes' parameter; move it into a var first
error E3900: specs/model-linear/model-hand-af-w11-mixed-nonlinear-moved-to-send.maxon:60:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-af-w11-mixed-nonlinear-moved-to-send.maxon:61:26: 'y' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'y.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-linear/model-hand-af-w11-mixed-nonlinear-moved-to-send.maxon:63:2: 'm' still holds its value at this 'return', which drops it, but 'Mx' cannot be dropped ('Mx' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `w13-union-built-in-branch` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-af-w13-union-built-in-branch.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-af-w13-union-built-in-branch.maxon:43:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-af-w13-union-built-in-branch.maxon:45:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-af-w13-union-built-in-branch.maxon:49:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-w13-union-built-in-branch.maxon:51:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-w14-match-then-rebuild-same-var -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `w14-match-then-rebuild-same-var` of redteamAF.hand_af8, in capmodel `reggio/REPORTRTAF.txt`.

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
error E2013: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3186: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:44:16: 'u' is borrowed by a binding of an enclosing match on 'u'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so change it after the match
error E3919: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:44:16: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:44:26: 'q' is borrowed, not owned, so it cannot be moved into parameter 'r'; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:48:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-af-w14-match-then-rebuild-same-var.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-af-m1-param-union-match-fin -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-param-union-match-fin` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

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

service Kx has stopPolicy Drain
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
error E2013: specs/model-linear/model-hand-af-m1-param-union-match-fin.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-af-m1-param-union-match-fin.maxon:43:22: the parameter 'u' of the message 'eat' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3919: specs/model-linear/model-hand-af-m1-param-union-match-fin.maxon:53:2: this try drops the error it catches without naming it, but 'Kx.eat.sendError' cannot be dropped ('Kx.eat.sendError' holds 'Sh' in the payload 'u' of its case 'serviceStopped'; 'Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: model-hand-af-m5-param-union-two-matches-in-two-behaviours -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m5-param-union-two-matches-in-two-behaviours` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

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

service Kx has stopPolicy Drain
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
error E2013: specs/model-linear/model-hand-af-m5-param-union-two-matches-in-two-behaviours.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-af-m5-param-union-two-matches-in-two-behaviours.maxon:43:20: the parameter 'u' of the message 'a' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3966: specs/model-linear/model-hand-af-m5-param-union-two-matches-in-two-behaviours.maxon:50:20: the parameter 'u' of the message 'b' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3919: specs/model-linear/model-hand-af-m5-param-union-two-matches-in-two-behaviours.maxon:60:2: this try drops the error it catches without naming it, but 'Kx.a.sendError' cannot be dropped ('Kx.a.sendError' holds 'Sh' in the payload 'u' of its case 'serviceStopped'; 'Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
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

service Kx has stopPolicy Drain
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
	a.stop()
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

service Kx has stopPolicy Drain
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
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-m10-behaviour-param-union-iso-fn -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m10-behaviour-param-union-iso-fn` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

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

service Kx has stopPolicy Drain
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
error E2013: specs/model-linear/model-hand-af-m10-behaviour-param-union-iso-fn.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-af-m10-behaviour-param-union-iso-fn.maxon:43:22: the parameter 'u' of the message 'eat' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3919: specs/model-linear/model-hand-af-m10-behaviour-param-union-iso-fn.maxon:57:2: this try drops the error it catches without naming it, but 'Kx.eat.sendError' cannot be dropped ('Kx.eat.sendError' holds 'Sh' in the payload 'u' of its case 'serviceStopped'; 'Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: model-hand-af-m12-behaviour-param-mixed-store-assign -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m12-behaviour-param-mixed-store-assign` of redteamAF.hand_af9, in capmodel `reggio/REPORTRTAF.txt`.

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

service Kx has stopPolicy Drain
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
error E2013: specs/model-linear/model-hand-af-m12-behaviour-param-mixed-store-assign.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-af-m12-behaviour-param-mixed-store-assign.maxon:52:22: the parameter 'u' of the message 'eat' takes a 'Mx', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mx'
error E3919: specs/model-linear/model-hand-af-m12-behaviour-param-mixed-store-assign.maxon:62:2: this try drops the error it catches without naming it, but 'Kx.eat.sendError' cannot be dropped ('Kx.eat.sendError' holds 'Mx' in the payload 'u' of its case 'serviceStopped'; 'Mx' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: model-hand-ag-t8-wo-payload -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `t8-wo-payload` of redteamAG.hand_ag1, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-t8-wo-payload.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-t8-wo-payload.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ag-t8-wo-payload.maxon:57:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-t8-wo-payload.maxon:58:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-t8-wo-payload.maxon:60:2: 'u' still holds its value at this 'return', which drops it, but 'Mq' cannot be dropped ('Mq' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service K has stopPolicy Drain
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
			cancelled(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.stop()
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

service K has stopPolicy Drain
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
			cancelled(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.stop()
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `s6-w4-none-in-both-then-held` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-s6-w4-none-in-both-then-held.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-s6-w4-none-in-both-then-held.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-s6-w4-none-in-both-then-held.maxon:50:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-s6-w4-none-in-both-then-held.maxon:52:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-s6-w4-none-in-both-then-held.maxon:55:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-s7-w4-none-loop-fill-consume -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `s7-w4-none-loop-fill-consume` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-s7-w4-none-loop-fill-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-s7-w4-none-loop-fill-consume.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-s7-w4-none-loop-fill-consume.maxon:51:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-s7-w4-none-loop-fill-consume.maxon:53:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-s7-w4-none-loop-fill-consume.maxon:56:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `s10-w3-local-from-plain-local` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-s10-w3-local-from-plain-local.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-s10-w3-local-from-plain-local.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ag-s10-w3-local-from-plain-local.maxon:57:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-s10-w3-local-from-plain-local.maxon:58:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-s10-w3-local-from-plain-local.maxon:60:2: 'u' still holds its value at this 'return', which drops it, but 'Mq' cannot be dropped ('Mq' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-s11-w3-local-inline-new -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `s11-w3-local-inline-new` of redteamAG.hand_ag17, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-s11-w3-local-inline-new.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-s11-w3-local-inline-new.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ag-s11-w3-local-inline-new.maxon:56:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-s11-w3-local-inline-new.maxon:57:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-s11-w3-local-inline-new.maxon:59:2: 'u' still holds its value at this 'return', which drops it, but 'Mq' cannot be dropped ('Mq' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service K has stopPolicy Drain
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
			cancelled(z) then eatSh(z)
		end 'x2'
	end 'h1'
	k.stop()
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `h8-handback-vacant-literal` of redteamAG.hand_ag18, in capmodel `reggio/REPORTRTAG.txt`.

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

service Cap1 has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	var v = Sh.none
	try k.takeSh(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then v = z
			cancelled(z) then v = z
		end 'x4'
	end 'h3'
	eatSh(v)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:43:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:64:18: 'p' is borrowed, not owned, so it cannot be moved into field 'p'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:64:24: 'q' is borrowed, not owned, so it cannot be moved into field 'q'; use 'q.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3966: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:75:25: the parameter 'u' of the message 'takeSh' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3966: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:82:25: the parameter 'u' of the message 'takeMp' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3966: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:89:25: the parameter 'u' of the message 'takeMx' takes a 'Mx', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mx'
error E3966: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:96:25: the parameter 'u' of the message 'takeMr' takes a 'Mr', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mr'
error E2013: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:104:8: 'self.n' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:114:17: 'qV' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:129:31: 'z' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-h8-handback-vacant-literal.maxon:130:26: 'z' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ag-h9-handback-overwrite-vacant -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `h9-handback-overwrite-vacant` of redteamAG.hand_ag18, in capmodel `reggio/REPORTRTAG.txt`.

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

service Cap1 has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	var v = Sh.none
	try k.takeSh(Sh.held(Rl.create(1))) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then v = z
			cancelled(z) then v = z
		end 'x4'
	end 'h3'
	v = Sh.none
	eatSh(v)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:43:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:64:18: 'p' is borrowed, not owned, so it cannot be moved into field 'p'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:64:24: 'q' is borrowed, not owned, so it cannot be moved into field 'q'; use 'q.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3966: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:75:25: the parameter 'u' of the message 'takeSh' takes a 'Sh', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Sh'
error E3966: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:82:25: the parameter 'u' of the message 'takeMp' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3966: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:89:25: the parameter 'u' of the message 'takeMx' takes a 'Mx', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mx'
error E3966: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:96:25: the parameter 'u' of the message 'takeMr' takes a 'Mr', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mr'
error E2013: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:104:8: 'self.n' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:114:17: 'qV' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:129:31: 'z' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-h9-handback-overwrite-vacant.maxon:130:26: 'z' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ag-b5-binder-named-like-scrutinee -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `b5-binder-named-like-scrutinee` of redteamAG.hand_ag19, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-b5-binder-named-like-scrutinee.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-b5-binder-named-like-scrutinee.maxon:39:13: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-ag-b5-binder-named-like-scrutinee.maxon:40:16: 'u' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-b5-binder-named-like-scrutinee.maxon:44:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-b5-binder-named-like-scrutinee.maxon:46:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-b6-binder-named-like-scrutinee-refill -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `b6-binder-named-like-scrutinee-refill` of redteamAG.hand_ag19, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-b6-binder-named-like-scrutinee-refill.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-b6-binder-named-like-scrutinee-refill.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-b6-binder-named-like-scrutinee-refill.maxon:46:13: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-ag-b6-binder-named-like-scrutinee-refill.maxon:47:16: 'u' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-b6-binder-named-like-scrutinee-refill.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v5-unique-case-overwritten -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `v5-unique-case-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v5-unique-case-overwritten.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-v5-unique-case-overwritten.maxon:46:2: this assignment drops the value that 'u' holds, but 'Uk' cannot be dropped ('Uk' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-ag-v5-unique-case-overwritten.maxon:48:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v5-unique-case-overwritten.maxon:51:2: 'u' still holds its value at this 'return', which drops it, but 'Uk' cannot be dropped ('Uk' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v6-iso-unique-case-overwritten -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `v6-iso-unique-case-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v6-iso-unique-case-overwritten.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-v6-iso-unique-case-overwritten.maxon:46:2: this assignment drops the value that 'u' holds, but 'Ui' cannot be dropped ('Ui' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-ag-v6-iso-unique-case-overwritten.maxon:48:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v6-iso-unique-case-overwritten.maxon:51:2: 'u' still holds its value at this 'return', which drops it, but 'Ui' cannot be dropped ('Ui' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v7-union-holding-union-none -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v7-union-holding-union-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v7-union-holding-union-none.maxon:33:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v7-union-holding-union-none.maxon:44:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-v7-union-holding-union-none.maxon:50:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v7-union-holding-union-none.maxon:57:2: this assignment drops the value that 'u' holds, but 'Un' cannot be dropped ('Un' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v7-union-holding-union-none.maxon:59:2: 'u' still holds its value at this 'return', which drops it, but 'Un' cannot be dropped ('Un' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v8-union-holding-held-union -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v8-union-holding-held-union` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v8-union-holding-held-union.maxon:33:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v8-union-holding-held-union.maxon:44:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-v8-union-holding-held-union.maxon:50:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v8-union-holding-held-union.maxon:57:2: this assignment drops the value that 'u' holds, but 'Un' cannot be dropped ('Un' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v8-union-holding-held-union.maxon:59:2: 'u' still holds its value at this 'return', which drops it, but 'Un' cannot be dropped ('Un' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v9-isolated-plain-case -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `v9-isolated-plain-case` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v9-isolated-plain-case.maxon:29:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v9-isolated-plain-case.maxon:50:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-v9-isolated-plain-case.maxon:51:19: 'b' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-linear/model-hand-ag-v9-isolated-plain-case.maxon:58:2: this assignment drops the value that 'u' holds, but 'Uh' cannot be dropped ('Uh' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v9-isolated-plain-case.maxon:60:2: 'u' still holds its value at this 'return', which drops it, but 'Uh' cannot be dropped ('Uh' holds 'Rl' in the payload 'x' of its case 'a'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v10-no-payload-case-of-three -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `v10-no-payload-case-of-three` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v10-no-payload-case-of-three.maxon:29:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v10-no-payload-case-of-three.maxon:48:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-v10-no-payload-case-of-three.maxon:49:13: 'b' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = b.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-v10-no-payload-case-of-three.maxon:55:2: this assignment drops the value that 'u' holds, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v10-no-payload-case-of-three.maxon:57:2: 'u' still holds its value at this 'return', which drops it, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v11-plain-payload-case -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `v11-plain-payload-case` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v11-plain-payload-case.maxon:29:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v11-plain-payload-case.maxon:48:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-v11-plain-payload-case.maxon:49:13: 'b' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = b.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-v11-plain-payload-case.maxon:55:2: this assignment drops the value that 'u' holds, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v11-plain-payload-case.maxon:57:2: 'u' still holds its value at this 'return', which drops it, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v12-plain-payload-aliased -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `v12-plain-payload-aliased` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:29:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:48:13: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:49:13: 'b' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = b.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:56:2: this assignment drops the value that 'u' holds, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3102: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:57:2: use of moved value 'b': its ownership moved to field 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-linear/model-hand-ag-v12-plain-payload-aliased.maxon:59:2: 'u' still holds its value at this 'return', which drops it, but 'Uq' cannot be dropped ('Uq' holds 'Rl' in the payload 'x' of its case 'r'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v21-vacant-loop-fill-then-none -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v21-vacant-loop-fill-then-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v21-vacant-loop-fill-then-none.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v21-vacant-loop-fill-then-none.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v21-vacant-loop-fill-then-none.maxon:52:4: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v21-vacant-loop-fill-then-none.maxon:54:4: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v21-vacant-loop-fill-then-none.maxon:59:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v22-vacant-loop-break-held -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v22-vacant-loop-break-held` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v22-vacant-loop-break-held.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v22-vacant-loop-break-held.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v22-vacant-loop-break-held.maxon:47:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v22-vacant-loop-break-held.maxon:50:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v22-vacant-loop-break-held.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v23-vacant-loop-continue -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v23-vacant-loop-continue` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v23-vacant-loop-continue.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v23-vacant-loop-continue.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v23-vacant-loop-continue.maxon:51:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v23-vacant-loop-continue.maxon:52:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v23-vacant-loop-continue.maxon:57:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v24-vacant-for-loop -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v24-vacant-for-loop` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:30:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:45:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:51:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:52:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3919: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:55:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:57:4: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v24-vacant-for-loop.maxon:61:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v29-vacant-shadow-same-scope -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `v29-vacant-shadow-same-scope` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v29-vacant-shadow-same-scope.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v29-vacant-shadow-same-scope.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v29-vacant-shadow-same-scope.maxon:50:3: 'u' still holds its value when its scope ends, which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v29-vacant-shadow-same-scope.maxon:53:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v29-vacant-shadow-same-scope.maxon:55:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v33-vacant-moved-then-refilled-then-overwritten` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten.maxon:47:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten.maxon:50:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v33-vacant-moved-then-refilled-then-overwritten.maxon:50:2: 'w' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v34-vacant-cond -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v34-vacant-cond` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:50:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:52:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:54:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v34-vacant-cond.maxon:56:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v35-vacant-match-arm-join -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v35-vacant-match-arm-join` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:47:13: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3919: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:48:16: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on; a match arm holds one statement, so set a result in the arm and leave after the match, or call a function that ends the value
error E3900: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:48:28: 'q' is borrowed, not owned, so it cannot be moved into field 'r'; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:50:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v35-vacant-match-arm-join.maxon:52:2: 'w' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v37-vacant-return-path -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v37-vacant-return-path` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:43:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:48:2: 'u' still holds its value when its scope ends, which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:50:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:51:3: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v37-vacant-return-path.maxon:53:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v39-vacant-scope-end-none -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "An assignment drops what a union variable holds by its type". Model program `v39-vacant-scope-end-none` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ag-v39-vacant-scope-end-none.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-v39-vacant-scope-end-none.maxon:38:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v39-vacant-scope-end-none.maxon:39:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v40-vacant-scope-end-after-if -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v40-vacant-scope-end-after-if` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v40-vacant-scope-end-after-if.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-v40-vacant-scope-end-after-if.maxon:43:3: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v40-vacant-scope-end-after-if.maxon:45:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v44-vacant-pair-none-overwrite-pair -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v44-vacant-pair-none-overwrite-pair` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v44-vacant-pair-none-overwrite-pair.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ag-v44-vacant-pair-none-overwrite-pair.maxon:38:2: this assignment drops the value that 'u' holds, but 'Sp' cannot be dropped ('Sp' holds 'Rl' in the payload 'a' of its case 'pair'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v44-vacant-pair-none-overwrite-pair.maxon:39:2: this assignment drops the value that 'u' holds, but 'Sp' cannot be dropped ('Sp' holds 'Rl' in the payload 'a' of its case 'pair'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v44-vacant-pair-none-overwrite-pair.maxon:40:2: 'u' still holds its value at this 'return', which drops it, but 'Sp' cannot be dropped ('Sp' holds 'Rl' in the payload 'a' of its case 'pair'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v45-vacant-twice-with-held-between-in-expr -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v45-vacant-twice-with-held-between-in-expr` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:44:9: 's' is borrowed, not owned, so it cannot be moved into the return value; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:49:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:50:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v45-vacant-twice-with-held-between-in-expr.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ag-v46-vacant-assign-from-call-returning-u -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v46-vacant-assign-from-call-returning-u` of redteamAG.hand_ag4, in capmodel `reggio/REPORTRTAG.txt`.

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
error E2013: specs/model-linear/model-hand-ag-v46-vacant-assign-from-call-returning-u.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ag-v46-vacant-assign-from-call-returning-u.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ag-v46-vacant-assign-from-call-returning-u.maxon:50:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v46-vacant-assign-from-call-returning-u.maxon:51:2: this assignment drops the value that 'u' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ag-v46-vacant-assign-from-call-returning-u.maxon:53:2: 'u' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Kb has stopPolicy Drain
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
				cancelled(z) then eatSh(z)
			end 'x3'
		end 'h2'
		i = j
		j = lg(0)
	end 'w1'
	a.stop()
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

<!-- test: model-hand-ah-i3-value-read-in-init-path -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i3-value-read-in-init-path` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-i3-value-read-in-init-path.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/model-linear/model-hand-ah-i3-value-read-in-init-path.maxon:47:2: 'w.n' cannot be changed because 'w' is a let; declare it with 'var'
error E3900: specs/model-linear/model-hand-ah-i3-value-read-in-init-path.maxon:49:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-i3-value-read-in-init-path.maxon:50:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ah-i3-value-read-in-init-path.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ah-i3-call-keeping-fresh -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i3-call-keeping-fresh` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-i3-call-keeping-fresh.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-i3-call-keeping-fresh.maxon:45:15: 'b' is borrowed, not owned, so it cannot be moved into field 'y'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ah-i3-call-keeping-fresh.maxon:52:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-i3-call-keeping-fresh.maxon:53:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ah-i3-call-keeping-fresh.maxon:55:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ah-i3-call-keeping-fresh-wo -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i3-call-keeping-fresh-wo` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:54:15: 'w' is borrowed, not owned, so it cannot be moved into field 'y'; use 'w.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:61:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:62:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ah-i3-call-keeping-fresh-wo.maxon:64:2: 'u' still holds its value at this 'return', which drops it, but 'Mq' cannot be dropped ('Mq' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ah-i3-assign-before -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i3-assign-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-i3-assign-before.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-i3-assign-before.maxon:49:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-i3-assign-before.maxon:50:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ah-i3-assign-before.maxon:52:2: 'u' still holds its value at this 'return', which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ah-i3-field-write-before -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i3-field-write-before` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:55:2: 'w.keep.n' cannot be changed because 'w' is a let; declare it with 'var'
error E3900: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:58:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:59:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-ah-i3-field-write-before.maxon:61:2: 'u' still holds its value at this 'return', which drops it, but 'Mq' cannot be dropped ('Mq' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

<!-- test: model-hand-ah-hb-handle-read-after-try -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `hb-handle-read-after-try` of redteamAH.hand_ah9, in capmodel `reggio/REPORTRTAH.txt`.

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

service Sk has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function take(consumes b Bx)
	end 'take'
	export function takeW(consumes w Wo)
	end 'takeW'
end 'Sk'

service Bm has stopPolicy Drain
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
			cancelled(z, _) then eatMp(z)
		end 'x2'
	end 'h1'
	try k.take(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3966: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:72:22: the parameter 'u' of the message 'eat' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3966: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:79:23: the parameter 'u' of the message 'eatN' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3900: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:89:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-hb-handle-read-after-try.maxon:90:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ah-hb-handle-not-read -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `hb-handle-not-read` of redteamAH.hand_ah9, in capmodel `reggio/REPORTRTAH.txt`.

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

service Sk has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function take(consumes b Bx)
	end 'take'
	export function takeW(consumes w Wo)
	end 'takeW'
end 'Sk'

service Bm has stopPolicy Drain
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
			cancelled(z, _) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:49:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3966: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:72:22: the parameter 'u' of the message 'eat' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3966: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:79:23: the parameter 'u' of the message 'eatN' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes u Mp'
error E3900: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:89:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-ah-hb-handle-not-read.maxon:90:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-aj-handback-iso -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `handback-iso` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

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

service Sm has stopPolicy Drain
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
			cancelled(q) then takeMpI(q)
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
```maxoncstderr
error E2013: specs/model-linear/model-hand-aj-handback-iso.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-aj-handback-iso.maxon:55:23: the parameter 'm' of the message 'take' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes m Mp'
error E3900: specs/model-linear/model-hand-aj-handback-iso.maxon:62:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-aj-handback-iso.maxon:63:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3900: specs/model-linear/model-hand-aj-handback-iso.maxon:75:35: 'q' is borrowed, not owned, so it cannot be moved into parameter 'm'; 'Mp' cannot be copied ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-aj-handback-iso.maxon:76:30: 'q' is borrowed, not owned, so it cannot be moved into parameter 'm'; 'Mp' cannot be copied ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3102: specs/model-linear/model-hand-aj-handback-iso.maxon:86:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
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
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `svc-leaf` of redteamAJ.hand_aj1, in capmodel `reggio/REPORTRTAJ.txt`.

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

service Sm has stopPolicy Drain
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
```maxoncstderr
error E2013: specs/model-linear/model-hand-aj-svc-leaf.maxon:33:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-aj-svc-leaf.maxon:60:23: the parameter 'm' of the message 'take' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes m Mp'
error E3900: specs/model-linear/model-hand-aj-svc-leaf.maxon:67:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-aj-svc-leaf.maxon:68:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3900: specs/model-linear/model-hand-aj-svc-leaf.maxon:74:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-aj-svc-leaf.maxon:80:10: 'm' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Ls' cannot be copied ('Ls' holds 'Rl' in the payload 'x' of its case 's0'; 'Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-aj-lmb-forward-plain -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `lmb-forward-plain` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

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
error E2013: specs/model-linear/model-hand-aj-lmb-forward-plain.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-aj-lmb-forward-plain.maxon:39:16: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-aj-lmb-forward-plain.maxon:55:2: 's' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-aj-lmb-match-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `lmb-match-consume` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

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
error E2013: specs/model-linear/model-hand-aj-lmb-match-consume.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-aj-lmb-match-consume.maxon:39:16: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-aj-lmb-match-consume.maxon:50:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-aj-lmb-match-consume.maxon:58:2: 's' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ak-byref-linear-control -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `byref-linear-control` of redteamAK.hand_ak2, in capmodel `reggio/REPORTRTAK.txt`.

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
error E2013: specs/model-linear/model-hand-ak-byref-linear-control.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ak-byref-linear-control.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ak-byref-linear-control.maxon:54:2: 's' still holds its value at this 'return', which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service SRf has stopPolicy Drain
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
	if r.peek() < 0 then panic("unreachable")
	if r.peek() < 0 then panic("unreachable")
	let s = spawn SRf.create(0)
	try s.take(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin()
			cancelled(q) then q.fin()
		end 'x2'
	end 'h1'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-s5-linear-swap -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-WHERE`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `s5-linear-swap` of redteamAP.hand_ap3, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-s5-linear-swap.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ap-s5-linear-swap.maxon:40:18: 's' is borrowed, not owned, so it cannot be moved into field 's'; 'Sh' cannot be copied ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ap-s5-linear-swap.maxon:45:23: this value is dropped when the statement ends, because nothing takes it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-ap-s5-linear-swap.maxon:48:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ap-s5-linear-swap.maxon:50:2: 'h' still holds its value at this 'return', which drops it, but 'Hl' cannot be dropped ('Hl' holds 'Sh' in its field 's'; 'Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-arms-finalize-different` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-m1-arms-finalize-different.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ap-m1-arms-finalize-different.maxon:36:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ap-m1-arms-finalize-different.maxon:44:2: 'q' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-ap-m1-arms-finalize-different.maxon:44:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-arms-finalize-one-names-other` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other.maxon:36:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other.maxon:43:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other-b -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-arms-finalize-one-names-other-b` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other-b.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other-b.maxon:36:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other-b.maxon:43:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-ap-m1-arms-finalize-one-names-other-c -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-arms-finalize-one-names-other-c` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other-c.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-ap-m1-arms-finalize-one-names-other-c.maxon:36:2: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-ap-m1-cond-loop-linear -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m1-cond-loop-linear` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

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
error E2013: specs/model-linear/model-hand-ap-m1-cond-loop-linear.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-ap-m1-cond-loop-linear.maxon:44:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-fa14-v-fill-then-assign-again -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `v-fill-then-assign-again` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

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
error E2013: specs/model-linear/model-hand-fa14-v-fill-then-assign-again.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa14-v-fill-then-assign-again.maxon:39:16: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-fa14-v-fill-then-assign-again.maxon:44:2: 'v' still holds its value when its scope ends, which drops it, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-fa14-v-fill-then-assign-again.maxon:45:2: this assignment drops the value that 'v' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-fa14-v-fill-then-assign-again.maxon:46:2: this assignment drops the value that 'v' holds, but 'Sh' cannot be dropped ('Sh' holds 'Rl' in the payload 'r' of its case 'held'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-fa14-l-fn-param-send-twice -->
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

service Zr has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	try a.take(r) otherwise (sendFailure) 'h3'
		match consumes sendFailure 'x4'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x4'
	end 'h3'
end 'sendIt'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	sendIt(Rl.create(0), a: a)
	a.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-fa14-l-fn-param-send-twice.maxon:61:13: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-fa14-l-self-then-self -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l-self-then-self` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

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
				cancelled(q) then q.g()
			end 'x2'
		end 'h1'
		self.g()
	end 'f'
	function g(destructs self)
	end 'g'
end 'Fz'

service Zr2 has stopPolicy Drain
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
error E3900: specs/model-linear/model-hand-fa14-l-self-then-self.maxon:14:28: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Fz' cannot be copied ('Fz' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-l-self-then-self.maxon:15:23: 'q' is borrowed, not owned, so it cannot be moved into a destructor; 'Fz' cannot be copied ('Fz' has a destructor), so move the whole value instead of copying it
error E3102: specs/model-linear/model-hand-fa14-l-self-then-self.maxon:18:3: use of moved value 'self': its ownership moved to parameter 't'
error E3966: specs/model-linear/model-hand-fa14-l-self-then-self.maxon:31:23: the parameter 't' of the message 'take' takes a 'Fz', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Fz'
```

<!-- test: model-hand-fa14-l-self-no-handback -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-SEND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l-self-no-handback` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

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

service Zr2 has stopPolicy Drain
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
error E3919: specs/model-linear/model-hand-fa14-l-self-no-handback.maxon:12:3: this try drops the error it catches without naming it, but 'Zr2.take.sendError' cannot be dropped ('Zr2.take.sendError' holds 'Fz' in the payload 't' of its case 'serviceStopped'; 'Fz' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
error E3966: specs/model-linear/model-hand-fa14-l-self-no-handback.maxon:25:23: the parameter 't' of the message 'take' takes a 'Fz', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes t Fz'
```

<!-- test: model-hand-fa14-l-param-dropped -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l-param-dropped` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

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
error E2013: specs/model-linear/model-hand-fa14-l-param-dropped.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3064: specs/model-linear/model-hand-fa14-l-param-dropped.maxon:32:2: result of pure function 'Rl.peek' must be used
error E3919: specs/model-linear/model-hand-fa14-l-param-dropped.maxon:36:9: this value is dropped when the statement ends, because nothing takes it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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
				cancelled(q) then q.g()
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

service Zr2 has stopPolicy Drain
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
	a.stop()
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
				cancelled(q) then q.g()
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

service Zr2 has stopPolicy Drain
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
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-own-consuming-self-dropped -->
The compiler refuses it with E3919, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `own-consuming-self-dropped` of redteamFA14.hand_fa14c, in capmodel `reggio/REPORTFA14.txt`.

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
error E3919: specs/model-linear/model-hand-fa14-own-consuming-self-dropped.maxon:10:11: 'self' still holds its value when its scope ends, which drops it, but 'Fz' cannot be dropped ('Fz' has a destructor); a 'Fz' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Zr has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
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
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa14-a-vf-fill-then-copy -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-vf-fill-then-copy` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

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
error E2013: specs/model-linear/model-hand-fa14-a-vf-fill-then-copy.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa14-a-vf-fill-then-copy.maxon:34:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-fa14-a-vf-fill-then-copy.maxon:39:2: 'v' still holds its value when its scope ends, which drops it, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/model-hand-fa14-a-vf-fill-then-copy.maxon:40:2: this assignment drops the value that 'v' holds, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-fa14-a-lp-sent-then-peeked -->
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

service Zr has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	_ = r.peek()
end 'g'

function main() returns ExitCode
	let a = spawn Zr.create(0)
	g(Rl.create(0), a: a)
	a.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-linear/model-hand-fa14-a-lp-sent-then-peeked.maxon:50:6: use of moved value 'r': its ownership moved to parameter 'r'
```

<!-- test: model-hand-fa14-a-lp-union-param-sent-twice -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-lp-union-param-sent-twice` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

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

service Zs has stopPolicy Drain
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
			cancelled(z) then later2(z)
		end 'x2'
	end 'h1'
	try k.takeS(s) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped(z) then later2(z)
			cancelled(z) then later2(z)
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
error E2013: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:38:24: the parameter 's' of the message 'takeS' takes a 'Sn', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes s Sn'
error E3900: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:46:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:53:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:58:14: 's' is borrowed, not owned, so it cannot be moved into parameter 's'; 'Sn' cannot be copied ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-a-lp-union-param-sent-twice.maxon:64:14: 's' is borrowed, not owned, so it cannot be moved into parameter 's'; 'Sn' cannot be copied ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-fa14-a-lp-param-then-isolated-decl-then-use -->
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
error E3102: specs/model-linear/model-hand-fa14-a-lp-param-then-isolated-decl-then-use.maxon:37:6: use of moved value 'r': its ownership moved to a cast
```

<!-- test: model-hand-fa14-a-lp-param-assigned-then-sent -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-DROP`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-lp-param-assigned-then-sent` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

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

service Zr has stopPolicy Drain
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
			cancelled(w) then w.fin(1)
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
error E2013: specs/model-linear/model-hand-fa14-a-lp-param-assigned-then-sent.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-fa14-a-lp-param-assigned-then-sent.maxon:38:23: the parameter 'r' of the message 'take' takes a 'Rl', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Rl'
error E3900: specs/model-linear/model-hand-fa14-a-lp-param-assigned-then-sent.maxon:44:10: 'r' is borrowed, not owned, so it cannot be moved into variable 'q'; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-a-lp-param-assigned-then-sent.maxon:48:27: 'w' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa14-a-lp-param-assigned-then-sent.maxon:49:22: 'w' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-fa16-plain-finalize -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `plain-finalize` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-fa16-plain-finalize.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa16-plain-finalize.maxon:46:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-fa16-plain-finalize.maxon:47:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-linear/model-hand-fa16-plain-finalize.maxon:58:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: model-hand-fa16-plain-relay -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `plain-relay` of redteamFA16.hand_fa16c, in capmodel `reggio/REPORTFA16.txt`.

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
```maxoncstderr
error E2013: specs/model-linear/model-hand-fa16-plain-relay.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa16-plain-relay.maxon:46:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-fa16-plain-relay.maxon:47:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-linear/model-hand-fa16-plain-relay.maxon:62:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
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
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `r-linear` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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
error E2013: specs/model-linear/model-hand-fa17-r-linear.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa17-r-linear.maxon:32:10: 'r' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-fa17-r-linear.maxon:40:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-fa17-m-consume -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `m-consume` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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
error E2013: specs/model-linear/model-hand-fa17-m-consume.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa17-m-consume.maxon:32:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-fa17-m-consume.maxon:38:2: 'r' still holds its value at this 'return', which drops it, but 'Rl' cannot be dropped ('Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: model-hand-fa17-m-relay-owned -->
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `m-relay-owned` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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
error E2013: specs/model-linear/model-hand-fa17-m-relay-owned.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa17-m-relay-owned.maxon:32:2: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-fa17-m-let-arg -->
The compiler refuses it with E2013, where the earlier model refused it by `R1-LET`, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `m-let-arg` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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
error E2013: specs/model-linear/model-hand-fa17-m-let-arg.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E2013: specs/model-linear/model-hand-fa17-m-let-arg.maxon:37:4: 'r' cannot be changed because 'r' is a let; declare it with 'var'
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
The compiler refuses it with E2013, where the earlier model refused it by `C-LEND`, by the rule of docs/DIFFERENCES.md "A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping". Model program `m-union` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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
error E2013: specs/model-linear/model-hand-fa17-m-union.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa17-m-union.maxon:34:19: 'r' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3919: specs/model-linear/model-hand-fa17-m-union.maxon:41:2: 's' still holds its value at this 'return', which drops it, but 'Sn' cannot be dropped ('Sn' holds 'Rl' in the payload 'r' of its case 'notSent'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

<!-- test: model-hand-fa23-p3-ok-local-use -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p3-ok-local-use` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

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

service Sm3 has stopPolicy Drain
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
			cancelled(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-fa23-p3-ok-local-use.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-fa23-p3-ok-local-use.maxon:51:23: the parameter 'm' of the message 'take' takes a 'Mp', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes m Mp'
error E3900: specs/model-linear/model-hand-fa23-p3-ok-local-use.maxon:58:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-fa23-p3-ok-local-use.maxon:59:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-fa23-p3-ok-marked -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p3-ok-marked` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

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

service Sm3 has stopPolicy Drain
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
			cancelled(z) then eatMp(z)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:28:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:58:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:59:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:63:18: 'm' still holds its value when its scope ends, which drops it, but 'Mp' cannot be dropped ('Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3900: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:65:14: 'x' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E2013: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:66:14: 'y' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = y.clone()', or change the subject itself instead of a binding of it
error E3919: specs/model-linear/model-hand-fa23-p3-ok-marked.maxon:72:2: 'sendFailure' still holds its value when its scope ends, which drops it, but 'Sm3.take.sendError' cannot be dropped ('Sm3.take.sendError' holds 'Mp' in the payload 'm' of its case 'serviceStopped'; 'Mp' holds 'Rl' in the payload 'x' of its case 'm0'; 'Rl' has a destructor); a 'Rl' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

service Sm3 has stopPolicy Drain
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
			cancelled(z) then eatMx(z)
		end 'x2'
	end 'h1'
	k.stop()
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

service Kx has stopPolicy Drain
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
			cancelled(q) then useI(q)
		end 'x2'
	end 'h1'
	k.stop()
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

service S has stopPolicy Drain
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
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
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

service S has stopPolicy Drain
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
	if r.peek() < 0 then panic("unreachable")
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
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

service S has stopPolicy Drain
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
	if r.peek() < 0 then panic("unreachable")
	if r.peek() < 0 then panic("unreachable")
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h1'
		match consumes sendFailure 'x2'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x2'
	end 'h1'
	s.stop()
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

service S has stopPolicy Drain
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
		if r.peek() < 0 then panic("unreachable")
		k = lg(0)
	end 'w1'
	let s = spawn S.create(0)
	try s.go(r) otherwise (sendFailure) 'h2'
		match consumes sendFailure 'x3'
			serviceStopped(q) then q.fin(1)
			cancelled(q) then q.fin(1)
		end 'x3'
	end 'h2'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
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
error E3102: specs/model-linear/model-hand-fa25-a-cond-linear-same-then-use.maxon:39:2: use of moved value 'r': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa25-a-cond-linear-two-vars -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-two-vars` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-two-vars.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-two-vars.maxon:38:11: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-two-vars.maxon:38:32: 'q' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-fa25-a-cond-linear-var-and-temp -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-var-and-temp` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-var-and-temp.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-var-and-temp.maxon:37:11: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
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
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-nested-two` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-nested-two.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-nested-two.maxon:38:12: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-nested-two.maxon:38:55: 'q' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-fa25-a-cond-linear-temp-beside-nested -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-temp-beside-nested` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested.maxon:37:44: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: model-hand-fa25-a-cond-linear-temp-beside-nested-sent -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-temp-beside-nested-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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

service S has stopPolicy Drain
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
			cancelled(h) then h.fin(1)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested-sent.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3966: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested-sent.maxon:42:21: the parameter 'r' of the message 'go' takes a 'Rl', which cannot be dropped, as a let, which only lends it, and a message's arguments move into its service, which must end them: declare it 'consumes r Rl'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested-sent.maxon:54:45: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
error E3900: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested-sent.maxon:56:27: 'h' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
error E3900: specs/model-linear/model-hand-fa25-a-cond-linear-temp-beside-nested-sent.maxon:57:22: 'h' is borrowed, not owned, so it cannot be moved into a destructor; 'Rl' cannot be copied ('Rl' has a destructor), so move the whole value instead of copying it
```

<!-- test: model-hand-fa25-a-cond-linear-nested-both-temps -->
The compiler refuses it with E2013, where the earlier model refused it by `R-LIN-COND`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-cond-linear-nested-both-temps` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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
error E2013: specs/model-linear/model-hand-fa25-a-cond-linear-nested-both-temps.maxon:23:8: 'self.code' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3919: specs/model-linear/model-hand-fa25-a-cond-linear-nested-both-temps.maxon:37:78: 'r' is moved into the result of a conditional or match here on one path only, so the other path would drop it, but 'Rl' cannot be dropped; move it on every path, or end it on every path
```

<!-- test: error.a-generic-service-is-not-given-an-owner-to-hold-in-its-state -->
An owner stays with the scope that holds it, so the factory of a service takes no owner, whatever the service's type
parameter is.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

service Cell uses T has stopPolicy Drain
	var held as T

	static function create(consumes v T) returns Self
		return Self{held: v}
	end 'create'

	export function ping()
		print("cell\n")
	end 'ping'
end 'Cell'

function main() returns ExitCode
	let c = spawn Cell.create(spawn Quiet.create())
	try c.ping() otherwise ignore
	c.stop()
	sleep(20)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/model-linear/error.a-generic-service-is-not-given-an-owner-to-hold-in-its-state.maxon:34:10: the parameter 'v' of the factory 'create' takes a 'Quiet.owner', which cannot cross into a service: 'Quiet.owner' is the owner of a service, which stays with the scope that holds it and gives a '.handle' to send instead; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.a-holder-of-an-owner-is-not-put-in-an-interface-value -->
An interface value crosses between threads with what it holds, and an owner does not.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

type Crew
	var worker as Quiet.owner

	static function make(consumes worker Quiet.owner) returns Crew
		return Crew{worker: worker}
	end 'make'

	function done(consumes self)
		self.worker.stop()
	end 'done'
end 'Crew'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Anything
end 'Anything'

extension Crew implements Anything
end 'Crew'

function hold(consumes value Anything)
	print("held\n")
end 'hold'

function main() returns ExitCode
	hold(Crew.make(spawn Quiet.create()))
	sleep(20)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-holder-of-an-owner-is-not-put-in-an-interface-value.maxon:61:2: a value of 'Crew' cannot be put in a 'Anything' value, which crosses between threads with what it holds: 'Quiet.owner' is the owner of a service, which stays with the scope that holds it and gives a '.handle' to send instead; keep it at 'Crew'
```

<!-- test: error.a-holder-of-an-owner-is-not-frozen -->
A frozen value is read by every thread at once, so it may hold only what crosses between threads.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

type Crew
	var worker as Quiet.owner

	static function make(consumes worker Quiet.owner) returns Crew
		return Crew{worker: worker}
	end 'make'

	function done(consumes self)
		self.worker.stop()
	end 'done'
end 'Crew'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	let c = freeze(Crew.make(spawn Quiet.create()))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: specs/model-linear/error.a-holder-of-an-owner-is-not-frozen.maxon:51:22: 'Crew' cannot be frozen: 'Quiet.owner' is the owner of a service, which stays with the scope that holds it and gives a '.handle' to send instead; a frozen value is read by every thread at once, so it may hold only what crosses between threads. Hold that part in a service, or freeze a value without it
```

<!-- test: error.an-error-that-holds-an-owner-and-is-named-by-a-handler-must-be-ended-by-it -->
The handler names the error, and leaving it still holding the owner of a service at its return would drop the owner.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

union OwnErr implements Error
	holding(q Quiet.owner)
end 'OwnErr'

function throwsOwner() returns Digit throws OwnErr
	throw OwnErr.holding(spawn Quiet.create())
end 'throwsOwner'

function main() returns ExitCode
	_ = try throwsOwner() otherwise (e) 'h'
		print("ignored e\n")
		return 0
	end 'h'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-error-that-holds-an-owner-and-is-named-by-a-handler-must-be-ended-by-it.maxon:32:3: 'e' still holds its value at this 'return', which drops it, but 'OwnErr' cannot be dropped ('OwnErr' holds 'Quiet.owner' in the payload 'q' of its case 'holding'; 'Quiet.owner' is the owner of a service, the one value that ends it); end the owners it holds, or move it on
```

<!-- test: error.a-closure-that-captures-a-holder-of-an-owner-is-refused -->
A closure drops what it owns when it ends, and the record it captures holds the owner of a service.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

type Crew
	var worker as Quiet.owner

	static function make(consumes worker Quiet.owner) returns Crew
		return Crew{worker: worker}
	end 'make'

	function done(consumes self)
		self.worker.stop()
	end 'done'
end 'Crew'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	if true 'in'
		let c = Crew.make(spawn Quiet.create())
		let f = function() gives c.worker.handle
		let h = f()
		try h.ping() otherwise ignore
	end 'in'
	sleep(5)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-closure-that-captures-a-holder-of-an-owner-is-refused.maxon:53:28: a closure drops what it owns, 'c' among it, but 'Crew' cannot be dropped ('Crew' holds 'Quiet.owner' in its field 'worker'; 'Quiet.owner' is the owner of a service, the one value that ends it); copy what the closure reads of 'c' into a 'let' before it and capture that, or make the closure in a function that is lent 'c' by a parameter, which the closure borrows
```

<!-- test: error.slots-of-values-with-a-destructor-left-at-a-return-say-to-empty-and-end-them -->
Slots of values that only a destructor ends cannot be dropped: the refusal says to take each value out and end it, and
then end the empty slots with `dropEmpty()`.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var s = Slots.from([make(1)])
	(try s.take(0) otherwise panic("x")).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.slots-of-values-with-a-destructor-left-at-a-return-say-to-empty-and-end-them.maxon:25:2: 's' still holds its value at this 'return', which drops it, but 'Slots with Resp' cannot be dropped ('Slots with Resp' holds '__SlotArray with Resp' in its field 'places'; '__SlotArray with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-closure-that-captures-an-owner-is-refused -->
The owner stays with the scope that holds it, so a closure takes a handle of its service.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function main() returns ExitCode
	let q = spawn Quiet.create()
	let f = function() gives q.handle
	let h = f()
	h.requestStop()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/model-linear/error.a-closure-that-captures-an-owner-is-refused.maxon:23:27: the closure captures 'q', the owner of a service, which ends its service once and stays with the scope that holds it: capture a handle of it, 'let h = q.handle', and send through that
```

<!-- test: error.an-owner-is-not-discarded-by-an-underscore -->
A discard drops the value, and an owner ends its service and is never dropped: only a spawn may be discarded.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function boss() returns Quiet.owner
	return spawn Quiet.create()
end 'boss'

function main() returns ExitCode
	_ = boss()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-owner-is-not-discarded-by-an-underscore.maxon:26:2: '_ =' would drop this 'Quiet.owner', which is or holds the owner of a service, and an owner ends its service and is never dropped; a one-shot discards the spawn itself, '_ = spawn W.f()', which stops the service as soon as it is made: bind the value and end the owner with 'stop()'
```

<!-- test: error.a-call-that-returns-an-owner-as-a-statement-is-refused -->
Nothing takes the owner the call returns, so the end of the statement would drop it.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function boss() returns Quiet.owner
	return spawn Quiet.create()
end 'boss'

function main() returns ExitCode
	boss()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-call-that-returns-an-owner-as-a-statement-is-refused.maxon:26:2: this value is dropped when the statement ends, because nothing takes it, but 'Quiet.owner' cannot be dropped ('Quiet.owner' is the owner of a service, the one value that ends it); end the owner with 'stop()', or move it on
```

<!-- test: error.a-tuple-pattern-that-discards-an-owner-is-refused -->
The `_` of the pattern discards the owner that the tuple holds.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function boss() returns Quiet.owner
	return spawn Quiet.create()
end 'boss'

function main() returns ExitCode
	let (a, _) = (1 as Digit, boss())
	print("done {a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-tuple-pattern-that-discards-an-owner-is-refused.maxon:28:2: '(a, _)' still holds its value at this 'return', which drops it, but '(Digit, Quiet.owner)' cannot be dropped ('(Digit, Quiet.owner)' holds 'Quiet.owner' in its field '1'; 'Quiet.owner' is the owner of a service, the one value that ends it); end the owners it holds, or move it on
```

<!-- test: error.an-owner-is-not-put-in-an-interface-value-through-an-extension -->
An interface value crosses between threads with what it holds, and the owner of a service does not.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Pings
	function pong()
end 'Pings'

extension __ServiceOwner implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceOwner'

function main() returns ExitCode
	let q = spawn Quiet.create()
	let v = q as Pings
	v.pong()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-owner-is-not-put-in-an-interface-value-through-an-extension.maxon:33:12: a value of 'Quiet.owner' cannot be put in a 'Pings' value, which crosses between threads with what it holds: 'Quiet.owner' is the owner of a service, which stays with the scope that holds it and gives a '.handle' to send instead; keep it at 'Quiet.owner'
```

<!-- test: error.an-owner-given-to-generic-code-whose-bound-does-not-end-it-is-refused -->
The generic function drops its argument, and nothing in its bound says a value of the type parameter can be dropped, so
the owner passed to it would be lost.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Pings
	function pong()
end 'Pings'

extension __ServiceOwner implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceOwner'

function p(consumes v X) uses X where X implements Pings
	v.pong()
end 'p'

function main() returns ExitCode
	let q = spawn Quiet.create()
	p(q)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-owner-given-to-generic-code-whose-bound-does-not-end-it-is-refused.maxon:31:12: 'v' still holds its value when its scope ends, which drops it, but 'X' cannot be dropped (the type parameter 'X' is not known to be Droppable); add the bound 'where X implements Droppable', or move it on
```

<!-- test: error.a-method-of-an-extension-of-the-owner-that-drops-it-is-refused -->
The method takes the owner and returns without ending its service.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

extension __ServiceOwner
	function pass(consumes self) returns bool
		return true
	end 'pass'
end '__ServiceOwner'

function main() returns ExitCode
	let q = spawn Quiet.create()
	print("{q.pass()}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-method-of-an-extension-of-the-owner-that-drops-it-is-refused.maxon:23:3: 'self' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: error.an-extension-method-of-the-owner-that-ends-in-a-drop-is-refused -->
The method prints and returns with the owner still held, which drops it.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

extension __ServiceOwner
	function lose(consumes self)
		print("lost\n")
	end 'lose'
end '__ServiceOwner'

function main() returns ExitCode
	let q = spawn Quiet.create()
	q.lose()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-extension-method-of-the-owner-that-ends-in-a-drop-is-refused.maxon:22:11: 'self' still holds the owner of a service when its scope ends, which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: error.a-message-that-throws-an-error-holding-an-owner-is-refused -->
The error would cross back to the sender, which cannot hold an owner, and the discard of the reply drops it.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

union Lost implements Error
	held(q Quiet.owner)
end 'Lost'

service Maker has stopPolicy Drain
	var n as Digit

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function give() returns Digit throws Lost
		return self.n
	end 'give'
end 'Maker'

function main() returns ExitCode
	let m = spawn Maker.create()
	_ = try m.give()
	m.stop()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3140: specs/model-linear/error.a-message-that-throws-an-error-holding-an-owner-is-refused.maxon:32:18: the message 'give' throws a 'Lost', which cannot cross back to the sender: 'Quiet.owner' is the owner of a service, which stays with the scope that holds it and gives a '.handle' to send instead
error E3919: specs/model-linear/error.a-message-that-throws-an-error-holding-an-owner-is-refused.maxon:39:12: this discard drops the reply of the message, but 'Promise with (Digit, Lost)' cannot be dropped ('Promise with (Digit, Lost)' holds 'Lost' as its error; 'Lost' holds 'Quiet.owner' in the payload 'q' of its case 'held'; 'Quiet.owner' is the owner of a service, the one value that ends it); `await` the promise and end the value it gives, or move it on
```

<!-- test: error.the-state-of-a-generic-service-that-holds-an-option-of-an-owner-must-be-ended -->
The service holds an option of its type argument, and an instance whose argument is an owner cannot be dropped when the
service stops.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

service Cell uses T has stopPolicy Drain
	var held as CellState with T

	static function create() returns Self
		return Self{held: CellState.vacant}
	end 'create'

	export function ping()
		print("cell\n")
	end 'ping'
end 'Cell'

typealias Cells = Cell with Quiet.owner

function main() returns ExitCode
	let c = spawn Cells.create()
	try c.ping() otherwise ignore
	c.stop()
	sleep(20)
	print("done\n")
	return 0
end 'main'

union CellState uses T
	occupied(value T)
	vacant
end 'CellState'
```
```maxoncstderr
error E3956: specs/model-linear/error.the-state-of-a-generic-service-that-holds-an-option-of-an-owner-must-be-ended.maxon:36:10: the state of the service 'Cell with Quiet.owner' cannot be dropped ('Cell with Quiet.owner' holds 'CellState with Quiet.owner' in its field 'held'; 'CellState with Quiet.owner' holds 'Quiet.owner' in the payload 'value' of its case 'occupied'; 'Quiet.owner' is the owner of a service, the one value that ends it), so the service cannot end it when it stops: declare 'service Cell implements Ends has stopPolicy Drain' and its 'function finish(consumes self)', which is given the state once the service has stopped, and end each such field there
```

<!-- test: a-generic-service-is-spawned-through-an-alias-of-an-instance-that-holds-no-owner -->
The alias names the instance of the service whose type argument is a plain number, which can be dropped.

```maxon
typealias Digit = int(0 to 99)

service Cell uses T has stopPolicy Drain
	var held as Array with T
	var n as Digit

	static function create(n Digit) returns Self
		return Self{held: Array.create(0) as Array with T, n: n}
	end 'create'

	export function ping()
		print("cell {self.n} {self.held.count()}\n")
	end 'ping'
end 'Cell'

typealias Cells = Cell with Digit

function main() returns ExitCode
	let c = spawn Cells.create(1)
	try c.ping() otherwise ignore
	c.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
cell 1 0
done
```
```exitcode
0
```

<!-- test: an-owner-lent-to-a-coroutine-is-accepted-where-the-promise-is-awaited -->
The coroutine only borrows the owner, so it is not dropped by a cancel, and the owner is ended after the await.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'

	export function ping()
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function look(q Quiet.owner) returns Digit
	try q.ping() otherwise ignore
	return 1
end 'look'

function main() returns ExitCode
	let q = spawn Quiet.create()
	let p = async look(q)
	print("{await p}\n")
	q.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
1
fin owner
done
```
```exitcode
0
```

<!-- test: a-coroutine-of-each-kind-of-result-is-cancelled-after-it-started -->
Interface values, closures, handles, nothing, errors, promises and arrays are each given by a coroutine that is
cancelled, and each is dropped.

```maxon
typealias Digit = int(0 to 99)

enum Plain implements Error
	bad
end 'Plain'

typealias N = Promise with Digit

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

function num(code Digit) returns Digit
	return code
end 'num'

interface Named
	function name() returns String
end 'Named'

type Nm implements Named
	static function create() returns Self
		return Self{}
	end 'create'

	function name() returns String
		return "nm"
	end 'name'
end 'Nm'

typealias DF = function() returns Digit

function mkN() returns Named
	return Nm.create() as Named
end 'mkN'

function mkF() returns DF
	let d = num(3)
	return function() gives d
end 'mkF'

function mkH(h Quiet.handle) returns Quiet.handle
	return h.clone()
end 'mkH'

function mkV()
end 'mkV'

function mkE() returns String throws Plain
	throw Plain.bad
end 'mkE'

function mkP() returns N
	return async num(4)
end 'mkP'

function mkArr() returns Array with String
	return ["a", "b"]
end 'mkArr'

function main() returns ExitCode
	let q = spawn Quiet.create()
	let h = q.handle
	let a = async mkN()
	let b = async mkF()
	let c = async mkH(h)
	let d = async mkV()
	let e = async mkE()
	let f = async mkP()
	let g = async mkArr()
	sleep(5)
	a.cancel()
	b.cancel()
	c.cancel()
	d.cancel()
	e.cancel()
	f.cancel()
	g.cancel()
	let g2 = async mkArr()
	g2.cancel()
	let e2 = async mkE()
	e2.cancel()
	let f2 = async mkP()
	f2.cancel()
	q.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
fin owner
done
```
```exitcode
0
```

<!-- test: an-array-of-values-with-a-destructor-walked-by-drain-needs-no-drop-empty -->
A drain takes every value out and ends it, and the empty array it leaves is dropped without a call.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = Array.create(0) as Array with Resp
	ps.push(make(1))
	for p in ps.drain() 'd'
		p.fin()
	end 'd'
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
done
```
```exitcode
0
```

<!-- test: error.a-break-out-of-a-drain-before-its-element-is-ended-names-the-element-with-the-rest -->
A `break` out of a walk of `drain()` before the walk's variable is ended drops the value it holds with those the walk has
not reached, and the walk's refusal names it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	var ps = Array.create(0) as Array with Resp
	ps.push(Resp.create(1))
	let stop = Clock.nowMs() > 0
	for p in ps.drain() 'd'
		if stop then break 'd'
		p.fin()
	end 'd'
	ps.dropEmpty()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-break-out-of-a-drain-before-its-element-is-ended-names-the-element-with-the-rest.maxon:21:16: a walk of 'ps.drain()' that ends early, by a 'break', a 'return' or a failure, drops the element 'p' holds and the elements it has not reached, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: fields-drained-one-after-another-need-no-drop-empty -->
An array that a drain left empty holds nothing while the fields beside it are drained in turn, in any order, so the
destructor's end drops three empty arrays.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'

	function doneBack(destructs self)
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
	end 'doneBack'

	function doneBare(destructs self)
		for r in a.drain() 'a'
			r.fin()
		end 'a'
		for r in b.drain() 'b'
			r.fin()
		end 'b'
		for r in c.drain() 'c'
			r.fin()
		end 'c'
	end 'doneBare'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	Three.create().doneBack()
	Three.create().doneBare()
	return 0
end 'main'
```
```stdout
fin 1
fin 2
fin 3
fin 3
fin 2
fin 1
fin 1
fin 2
fin 3
```
```exitcode
0
```

<!-- test: a-drained-field-stays-empty-while-the-fields-beside-it-are-used -->
A push to a field beside the drained one, a read, an assignment and a `mutates` argument of it use that field alone.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		self.b.push(Resp.create(4))
		add(self.b, code: 5)
		self.tally = 7
		print("{self.b.count()} {self.tally}\n")
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		self.b = of(6)
		for r in self.b.drain() 'again'
			r.fin()
		end 'again'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function add(mutates into Resps, code Digit)
	into.push(Resp.create(code))
end 'add'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```stdout
fin 1
3 7
fin 2
fin 4
fin 5
fin 6
fin 3
```
```exitcode
0
```

<!-- test: a-drained-field-stays-empty-while-the-fields-beside-it-are-moved-out-or-exchanged -->
A field beside the drained one is ended with `dropEmpty()`, moved out and assigned again, or emptied by an `exchange`.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		self.b.dropEmpty()
		finAll(self.c)
		self.c = of(8)
		finAll(exchange(self.c, value: of(9)))
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```stdout
fin 1
fin 2
fin 3
fin 8
fin 9
```
```exitcode
0
```

<!-- test: a-drained-field-stays-empty-through-loops-branches-and-tries-over-the-fields-beside-it -->
A `while` that takes values with `pop()`, a `break` and a `continue`, a branch, a `try` with a handler, one that leaves and a
closure that changes a field use none of the arrays drained before them.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

enum Odd implements Error
	odd
end 'Odd'

typealias Act = function() mutates captures

function run(mutates act Act)
	act()
end 'run'

function risky(n Digit) returns Digit throws Odd
	if n > 50 then throw Odd.odd
	return n
end 'risky'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		run(function() gives self.b.push(Resp.create(4)))
		while self.b.count() > 0 'taken'
			let r = self.b.pop()
			r.fin()
		end 'taken'
		self.b.dropEmpty()
		for n in 0 upto 5 'counted'
			if n == 1 then continue 'counted'
			if n == 3 then break 'counted'
			self.tally = n
		end 'counted'
		if self.tally > 1 then self.tally = 60
		let n = try risky(self.tally) otherwise 9
		print("{n} {self.tally}\n")
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
		let m = try risky(self.tally) otherwise return
		print("{m}\n")
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```stdout
fin 1
fin 4
fin 2
9 60
fin 3
```
```exitcode
0
```

<!-- test: fields-of-a-field-and-locals-drained-beside-each-other-need-no-drop-empty -->
The fields of a field, a field beside it, two locals and the fields of a third are each a place of their own.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'
end 'Three'

type Nest
	var inner as Three
	var beside as Resps

	static function create() returns Self
		return Self{inner: Three.create(), beside: of(4)}
	end 'create'

	function done(destructs self)
		for r in self.inner.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.beside.drain() 'beside'
			r.fin()
		end 'beside'
		self.inner.tally = 1
		for r in self.inner.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.inner.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Nest'

function main() returns ExitCode
	Nest.create().done()
	var x = of(5)
	var y = of(6)
	var three = Three.create()
	for r in x.drain() 'x'
		r.fin()
	end 'x'
	for r in three.a.drain() 'a'
		r.fin()
	end 'a'
	for r in y.drain() 'y'
		r.fin()
	end 'y'
	for r in three.c.drain() 'c'
		r.fin()
	end 'c'
	for r in three.b.drain() 'b'
		r.fin()
	end 'b'
	return 0
end 'main'
```
```stdout
fin 2
fin 4
fin 1
fin 3
fin 5
fin 1
fin 6
fin 3
fin 2
```
```exitcode
0
```

<!-- test: an-array-drained-on-one-path-and-moved-out-on-the-other-holds-nothing-where-they-meet -->
One path drains the array and the other moves it out, a field or a local, so neither path has a value left to drop.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		if self.tally == 0 'zero'
			for r in self.a.drain() 'a'
				r.fin()
			end 'a'
		end 'zero' else 'other'
			finAll(self.a)
		end 'other'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	var x = of(4)
	if x.count() == 0 'none'
		for r in x.drain() 'x'
			r.fin()
		end 'x'
	end 'none' else 'some'
		finAll(x)
	end 'some'
	return 0
end 'main'
```
```stdout
fin 1
fin 2
fin 3
fin 4
```
```exitcode
0
```

<!-- test: error.a-drained-field-filled-again-in-the-drain-of-another-is-still-to-be-ended -->
The body of the second drain gives the first field a value, by a push or by a call, which the destructor's end would drop.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
			self.a.push(Resp.create(4))
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'

	function doneByCall(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
			add(self.a)
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'doneByCall'
end 'Three'

function add(mutates into Resps)
	into.push(Resp.create(5))
end 'add'

function main() returns ExitCode
	Three.create().done()
	Three.create().doneByCall()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-field-filled-again-in-the-drain-of-another-is-still-to-be-ended.maxon:34:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-filled-again-in-the-drain-of-another-is-still-to-be-ended.maxon:47:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-drained-field-assigned-a-new-array-is-still-to-be-ended -->
An assignment to the drained field, by its bare name too, and where another field was moved out before it, gives it a value.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		self.a = of(4)
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'

	function doneBare(destructs self)
		for r in a.drain() 'a'
			r.fin()
		end 'a'
		for r in b.drain() 'b'
			r.fin()
		end 'b'
		a = of(4)
		for r in c.drain() 'c'
			r.fin()
		end 'c'
	end 'doneBare'

	function doneMoved(destructs self)
		finAll(self.c)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		self.a = of(4)
	end 'doneMoved'

	function doneMovedBare(destructs self)
		finAll(c)
		for r in a.drain() 'a'
			r.fin()
		end 'a'
		for r in b.drain() 'b'
			r.fin()
		end 'b'
		a = of(4)
	end 'doneMovedBare'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	Three.create().doneBare()
	Three.create().doneMoved()
	Three.create().doneMovedBare()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-field-assigned-a-new-array-is-still-to-be-ended.maxon:41:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-assigned-a-new-array-is-still-to-be-ended.maxon:54:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-assigned-a-new-array-is-still-to-be-ended.maxon:67:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-assigned-a-new-array-is-still-to-be-ended.maxon:78:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-second-assignment-to-a-drained-field-drops-what-the-first-gave -->
The first assignment replaces an empty array and the second one that holds a value.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in a.drain() 'a'
			r.fin()
		end 'a'
		a = of(4)
		a = of(5)
		for r in a.drain() 'again'
			r.fin()
		end 'again'
		for r in b.drain() 'b'
			r.fin()
		end 'b'
		for r in c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-second-assignment-to-a-drained-field-drops-what-the-first-gave.maxon:39:3: this assignment drops the value that 'a' holds, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-drain-of-another-field-left-by-a-break-drops-what-it-has-not-reached -->
The first field stays empty, and the second drain, left by a `break`, drops the values still in the second.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
			if self.tally == 0 then break 'b'
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drain-of-another-field-left-by-a-break-drops-what-it-has-not-reached.maxon:40:28: a walk of 'self.b.drain()' that ends early, by a 'break', a 'return' or a failure, drops the elements it has not reached, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.a-drained-field-is-still-to-be-ended-once-the-whole-record-was-given-to-be-changed -->
A method that `mutates self`, called by its bare name too, and a function given the record as `mutates` may fill any field.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function refill(mutates self)
		self.a.push(Resp.create(4))
	end 'refill'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		self.refill()
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'

	function doneBare(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		refill()
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'doneBare'
end 'Three'

type Loose
	export var a as Resps
	export var b as Resps

	static function create() returns Self
		return Self{a: of(5), b: of(6)}
	end 'create'
end 'Loose'

function refilled(mutates loose Loose)
	loose.a.push(Resp.create(7))
end 'refilled'

function main() returns ExitCode
	Three.create().done()
	Three.create().doneBare()
	var loose = Loose.create()
	for r in loose.a.drain() 'a'
		r.fin()
	end 'a'
	refilled(loose)
	for r in loose.b.drain() 'b'
		r.fin()
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-field-is-still-to-be-ended-once-the-whole-record-was-given-to-be-changed.maxon:38:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-is-still-to-be-ended-once-the-whole-record-was-given-to-be-changed.maxon:51:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-is-still-to-be-ended-once-the-whole-record-was-given-to-be-changed.maxon:89:2: 'loose.a' still holds its value at this 'return', which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-drained-field-is-still-to-be-ended-once-a-place-in-it-was-lent-to-be-changed -->
`first` lends the field to be changed, and what is pushed through the lend is in the field.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function first(mutates self) returns borrowed Resps
		return self.a
	end 'first'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		self.first().push(Resp.create(4))
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-field-is-still-to-be-ended-once-a-place-in-it-was-lent-to-be-changed.maxon:38:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-drained-array-that-a-closure-may-fill-is-still-to-be-ended -->
The closure that a call runs between the drains pushes to the drained array, a field or a local.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

typealias Act = function() mutates captures

function run(mutates act Act)
	act()
end 'run'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		run(function() gives self.a.push(Resp.create(4)))
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	var x = of(5)
	var y = of(6)
	for r in x.drain() 'x'
		r.fin()
	end 'x'
	run(function() gives x.push(Resp.create(7)))
	for r in y.drain() 'y'
		r.fin()
	end 'y'
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-array-that-a-closure-may-fill-is-still-to-be-ended.maxon:40:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-array-that-a-closure-may-fill-is-still-to-be-ended.maxon:65:2: 'x' still holds its value at this 'return', which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-drained-field-filled-again-on-one-path-is-still-to-be-ended -->
A branch, a loop that may run no pass, and a handler of a failure each fill the drained field on one path only.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

enum Odd implements Error
	odd
end 'Odd'

function risky(n Digit) throws Odd
	if n > 50 then throw Odd.odd
end 'risky'

type Three
	export var a as Resps
	export var b as Resps
	export var c as Resps
	export var tally as Digit

	static function create() returns Self
		return Self{a: of(1), b: of(2), c: of(3), tally: 0}
	end 'create'

	function done(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		if self.tally > 5 then self.a.push(Resp.create(4))
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'done'

	function doneLoop(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for n in 0 upto self.tally 'n'
			self.a.push(Resp.create(n))
		end 'n'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
	end 'doneLoop'

	function doneHandler(destructs self)
		for r in self.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.c.drain() 'c'
			r.fin()
		end 'c'
		try risky(self.tally) otherwise 'failed'
			self.a.push(Resp.create(4))
		end 'failed'
	end 'doneHandler'
end 'Three'

function main() returns ExitCode
	Three.create().done()
	Three.create().doneLoop()
	Three.create().doneHandler()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-drained-field-filled-again-on-one-path-is-still-to-be-ended.maxon:42:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-filled-again-on-one-path-is-still-to-be-ended.maxon:55:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.a-drained-field-filled-again-on-one-path-is-still-to-be-ended.maxon:70:11: 'self.a' still holds its value when its scope ends, which drops it, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-record-whose-arrays-were-all-drained-is-still-ended-by-its-destructor -->
Drains take a record's values and not the record, so one whose type has a destructor is ended by a call of it: a local, a field
of a local and a local given another value.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Book
	export var pages as Resps

	static function create() returns Self
		return Self{pages: of(1)}
	end 'create'

	function shut(destructs self)
		print("shut\n")
		finAll(self.pages)
	end 'shut'
end 'Book'

type Shelf
	export var book as Book
	export var loose as Resps

	static function create() returns Self
		return Self{book: Book.create(), loose: of(2)}
	end 'create'
end 'Shelf'

function main() returns ExitCode
	var book = Book.create()
	for r in book.pages.drain() 'pages'
		r.fin()
	end 'pages'
	var shelf = Shelf.create()
	for r in shelf.loose.drain() 'loose'
		r.fin()
	end 'loose'
	for r in shelf.book.pages.drain() 'inner'
		r.fin()
	end 'inner'
	var other = Book.create()
	for r in other.pages.drain() 'others'
		r.fin()
	end 'others'
	other = Book.create()
	other.shut()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.a-record-whose-arrays-were-all-drained-is-still-ended-by-its-destructor.maxon:69:2: this assignment drops the value that 'other' holds, but 'Book' cannot be dropped ('Book' has a destructor); a 'Book' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/error.a-record-whose-arrays-were-all-drained-is-still-ended-by-its-destructor.maxon:71:2: 'book' still holds its value at this 'return', which drops it, but 'Book' cannot be dropped ('Book' has a destructor); a 'Book' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/error.a-record-whose-arrays-were-all-drained-is-still-ended-by-its-destructor.maxon:71:2: 'shelf.book' still holds its value at this 'return', which drops it, but 'Book' cannot be dropped ('Book' has a destructor); a 'Book' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-field-whose-parts-drains-left-empty-is-assigned-with-nothing-dropped -->
An assignment over a record in a field finds nothing to drop where drains left each array in it empty: at one field and at two,
of a local, of `self` in a destructor and in a method, by its bare name, of a `mutates` parameter and of a tuple, and at every
pass of a loop.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Inner
	export var a as Resps
	export var b as Resps
	export var note as String

	static function create(code Digit) returns Self
		return Self{a: of(code), b: of(code), note: "note {code}"}
	end 'create'
end 'Inner'

function endInner(consumes ended Inner)
	var inner = ended
	for r in inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in inner.b.drain() 'b'
		r.fin()
	end 'b'
end 'endInner'

type Outer
	export var inner as Inner
	export var c as Resps

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code), c: of(code)}
	end 'create'
end 'Outer'

function endOuter(consumes outer Outer)
	endInner(outer.inner)
	var c = outer.c
	for r in c.drain() 'c'
		r.fin()
	end 'c'
end 'endOuter'

type Crate
	export var outer as Outer
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{outer: Outer.create(code), tally: 0}
	end 'create'

	function renew(mutates self)
		for r in outer.inner.a.drain() 'a'
			r.fin()
		end 'a'
		for r in outer.inner.b.drain() 'b'
			r.fin()
		end 'b'
		for r in outer.c.drain() 'c'
			r.fin()
		end 'c'
		outer = Outer.create(5)
	end 'renew'

	function done(destructs self)
		for r in self.outer.inner.b.drain() 'b'
			r.fin()
		end 'b'
		for r in self.outer.inner.a.drain() 'a'
			r.fin()
		end 'a'
		self.outer.inner = Inner.create(6)
		endOuter(self.outer)
	end 'done'
end 'Crate'

function renewInner(mutates outer Outer)
	for r in outer.inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in outer.inner.b.drain() 'b'
		r.fin()
	end 'b'
	outer.inner = Inner.create(4)
end 'renewInner'

function main() returns ExitCode
	print("a field\n")
	var one = Outer.create(1)
	for r in one.inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in one.inner.b.drain() 'b'
		r.fin()
	end 'b'
	one.inner = Inner.create(2)
	print("a parameter\n")
	renewInner(one)
	endOuter(one)
	print("self\n")
	var crate = Crate.create(3)
	crate.renew()
	crate.done()
	print("a tuple\n")
	var pair = (Inner.create(7), 1 as Digit)
	for _ in 0 upto 2 'again'
		for r in pair.0.a.drain() 'a'
			r.fin()
		end 'a'
		for r in pair.0.b.drain() 'b'
			r.fin()
		end 'b'
		pair.0 = Inner.create(8)
	end 'again'
	let (last, count) = pair
	endInner(last)
	return 0 if count == 1 else 1
end 'main'
```
```stdout
a field
fin 1
fin 1
a parameter
fin 2
fin 2
fin 4
fin 4
fin 1
self
fin 3
fin 3
fin 3
fin 5
fin 5
fin 6
fin 6
fin 5
a tuple
fin 7
fin 7
fin 8
fin 8
fin 8
fin 8
```
```exitcode
0
```

<!-- test: a-field-that-lost-each-part-by-a-drain-or-a-move-is-assigned-with-nothing-dropped -->
A part moved out and a part that a drain left empty hold nothing alike, whichever went first and whichever path a run took, and
a part that needs no end is dropped by the assignment.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Inner
	export var a as Resps
	export var b as Resps
	export var note as String

	static function create(code Digit) returns Self
		return Self{a: of(code), b: of(code), note: "note {code}"}
	end 'create'
end 'Inner'

type Crate
	export var inner as Inner
	export var c as Resps

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code), c: of(code)}
	end 'create'

	function done(destructs self, movesFirst bool)
		if movesFirst 'moved'
			finAll(inner.a)
			for r in inner.b.drain() 'b'
				r.fin()
			end 'b'
		end 'moved' else 'drained'
			for r in inner.a.drain() 'a'
				r.fin()
			end 'a'
			finAll(inner.b)
		end 'drained'
		inner = Inner.create(9)
		finAll(self.inner.b)
		for r in self.inner.a.drain() 'again'
			r.fin()
		end 'again'
		self.inner = Inner.create(8)
		finAll(inner.a)
		finAll(inner.b)
		finAll(c)
	end 'done'
end 'Crate'

type Tray
	export var inner as Inner
	export var c as Resps

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code), c: of(code)}
	end 'create'
end 'Tray'

type Holder
	export var crate as Tray
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{crate: Tray.create(code), tally: 0}
	end 'create'
end 'Holder'

function endInner(consumes inner Inner)
	finAll(inner.a)
	finAll(inner.b)
end 'endInner'

function main() returns ExitCode
	Crate.create(1).done(true)
	Crate.create(2).done(false)
	print("two fields down\n")
	var holder = Holder.create(3)
	endInner(holder.crate.inner)
	for r in holder.crate.c.drain() 'c'
		r.fin()
	end 'c'
	holder.crate = Tray.create(4)
	finAll(holder.crate.c)
	finAll(holder.crate.inner.b)
	for r in holder.crate.inner.a.drain() 'a'
		r.fin()
	end 'a'
	holder.crate = Tray.create(5)
	endInner(holder.crate.inner)
	finAll(holder.crate.c)
	return 0
end 'main'
```
```stdout
fin 1
fin 1
fin 9
fin 9
fin 8
fin 8
fin 1
fin 2
fin 2
fin 9
fin 9
fin 8
fin 8
fin 2
two fields down
fin 3
fin 3
fin 3
fin 4
fin 4
fin 4
fin 5
fin 5
fin 5
```
```exitcode
0
```

<!-- test: a-promise-beside-a-part-that-holds-nothing-is-cancelled-with-the-record -->
What a record holds beside an array that was drained or moved out is dropped as a part of the record: a promise there, which only
a local must await, is cancelled by an assignment over the record and at the end of its scope, and one awaited on one path only
is cancelled on the other.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

function slow(code Digit) returns Digit
	return code
end 'slow'

type Call
	export var answer as Promise with Digit
	export var a as Resps

	static function create(code Digit) returns Self
		return Self{answer: async slow(code), a: of(code)}
	end 'create'
end 'Call'

type Line
	export var call as Call
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{call: Call.create(code), tally: code}
	end 'create'
end 'Line'

function walk(code Digit)
	var line = Line.create(code)
	for r in line.call.a.drain() 'a'
		r.fin()
	end 'a'
	if line.tally > 5 then print("awaited {await line.call.answer}\n")
	line.call = Call.create(3)
	finAll(line.call.a)
end 'walk'

function main() returns ExitCode
	walk(1)
	walk(6)
	return 0
end 'main'
```
```stdout
fin 1
fin 3
fin 6
awaited 6
fin 3
```
```exitcode
0
```

<!-- test: error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value -->
A part that no drain reached, one given a value after its drain, by a push, a call or an assignment, also where the part beside it
was moved out, and one drained on one path only are each named by the assignment that drops them.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Inner
	export var a as Resps
	export var b as Resps

	static function create(code Digit) returns Self
		return Self{a: of(code), b: of(code)}
	end 'create'

	function fill(mutates self)
		b.push(Resp.create(9))
	end 'fill'
end 'Inner'

type Outer
	export var inner as Inner
	export var c as Resps

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code), c: of(code)}
	end 'create'
end 'Outer'

type Crate
	export var outer as Outer
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{outer: Outer.create(code), tally: code}
	end 'create'

	function unreached(mutates self)
		for r in outer.inner.a.drain() 'a'
			r.fin()
		end 'a'
		for r in outer.inner.b.drain() 'b'
			r.fin()
		end 'b'
		outer = Outer.create(2)
	end 'unreached'

	function pushed(mutates self)
		for r in self.outer.inner.a.drain() 'a'
			r.fin()
		end 'a'
		for r in self.outer.inner.b.drain() 'b'
			r.fin()
		end 'b'
		self.outer.inner.b.push(Resp.create(3))
		self.outer.inner = Inner.create(2)
	end 'pushed'
end 'Crate'

function called(mutates outer Outer)
	for r in outer.inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in outer.inner.b.drain() 'b'
		r.fin()
	end 'b'
	outer.inner.fill()
	outer.inner = Inner.create(2)
end 'called'

function onePath(mutates outer Outer, drains bool)
	for r in outer.inner.a.drain() 'a'
		r.fin()
	end 'a'
	if drains 'drains'
		for r in outer.inner.b.drain() 'b'
			r.fin()
		end 'b'
	end 'drains'
	outer.inner = Inner.create(2)
end 'onePath'

function main() returns ExitCode
	var crate = Crate.create(1)
	crate.unreached()
	crate.pushed()
	called(crate.outer)
	onePath(crate.outer, drains: true)
	finAll(crate.outer.inner.a)
	for r in crate.outer.inner.b.drain() 'b'
		r.fin()
	end 'b'
	crate.outer.inner.a = of(4)
	crate.outer.inner = Inner.create(5)
	crate.outer.inner = Inner.create(6)
	finAll(crate.outer.inner.a)
	finAll(crate.outer.inner.b)
	finAll(crate.outer.c)
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:68:3: this assignment drops the value that 'outer.c' holds, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:79:3: this assignment drops the value that 'self.outer.inner.b' holds, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:91:2: this assignment drops the value that 'outer.inner' holds, but 'Inner' cannot be dropped ('Inner' holds 'Array with Resp' in its field 'a'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:103:2: this assignment drops the value that 'outer.inner.b' holds, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:117:2: this assignment drops the value that 'crate.outer.inner.a' holds, but 'Array with Resp' cannot be dropped ('Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-that-may-hold-a-value.maxon:118:2: this assignment drops the value that 'crate.outer.inner' holds, but 'Inner' cannot be dropped ('Inner' holds 'Array with Resp' in its field 'a'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.an-assignment-over-a-field-drops-the-part-whose-drain-a-break-leaves -->
The walk that the `break` leaves drops what it has not reached, which is refused there.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

type Inner
	export var a as Resps
	export var b as Resps

	static function create(code Digit) returns Self
		return Self{a: of(code), b: of(code)}
	end 'create'
end 'Inner'

type Crate
	export var inner as Inner
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code), tally: code}
	end 'create'
end 'Crate'

function renew(mutates crate Crate)
	for r in crate.inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in crate.inner.b.drain() 'b'
		r.fin()
		if crate.tally > 3 then break 'b'
	end 'b'
	crate.inner = Inner.create(2)
end 'renew'

function main() returns ExitCode
	var crate = Crate.create(1)
	renew(crate)
	for r in crate.inner.a.drain() 'a'
		r.fin()
	end 'a'
	for r in crate.inner.b.drain() 'b'
		r.fin()
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-the-part-whose-drain-a-break-leaves.maxon:48:27: a walk of 'crate.inner.b.drain()' that ends early, by a 'break', a 'return' or a failure, drops the elements it has not reached, but 'Resp' cannot be dropped ('Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.an-assignment-over-a-field-drops-a-drained-record-that-has-a-destructor-a-union-and-a-collection -->
A record whose type has a destructor is ended by a call of it, however empty its arrays are, whether it is what the assignment
replaces, lies in it or holds the arrays through a field. A drain inside a union's payload or a collection's element leaves
nothing known of the union or the collection.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias Resps = Array with Resp

function of(code Digit) returns Resps
	var made = Resps.create(0)
	made.push(Resp.create(code))
	return made
end 'of'

function finAll(consumes all Resps)
	var rest = all
	for r in rest.drain() 'rest'
		r.fin()
	end 'rest'
end 'finAll'

type Inner
	export var a as Resps

	static function create(code Digit) returns Self
		return Self{a: of(code)}
	end 'create'
end 'Inner'

type Book
	export var inner as Inner

	static function create(code Digit) returns Self
		return Self{inner: Inner.create(code)}
	end 'create'

	function shut(destructs self)
		finAll(self.inner.a)
	end 'shut'
end 'Book'

type Shelf
	export var book as Book
	export var loose as Resps

	static function create(code Digit) returns Self
		return Self{book: Book.create(code), loose: of(code)}
	end 'create'
end 'Shelf'

type Room
	export var shelf as Shelf
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{shelf: Shelf.create(code), tally: code}
	end 'create'
end 'Room'

function ofBooks(mutates room Room)
	for r in room.shelf.loose.drain() 'loose'
		r.fin()
	end 'loose'
	for r in room.shelf.book.inner.a.drain() 'a'
		r.fin()
	end 'a'
	room.shelf.book = Book.create(2)
	for r in room.shelf.book.inner.a.drain() 'again'
		r.fin()
	end 'again'
	room.shelf = Shelf.create(3)
end 'ofBooks'

union Slot
	empty
	full(inner Inner)
end 'Slot'

typealias Inners = Array with Inner

type Mixed
	export var slot as Slot
	export var inners as Inners
	export var a as Resps

	static function create(code Digit) returns Self
		var inners = Inners.create(0)
		inners.push(Inner.create(code))
		return Self{slot: Slot.full(Inner.create(code)), inners: inners, a: of(code)}
	end 'create'
end 'Mixed'

type Tray
	export var mixed as Mixed
	export var tally as Digit

	static function create(code Digit) returns Self
		return Self{mixed: Mixed.create(code), tally: code}
	end 'create'
end 'Tray'

function drainInner(mutates inner Inner)
	for r in inner.a.drain() 'a'
		r.fin()
	end 'a'
end 'drainInner'

function ofMixed(mutates tray Tray)
	match tray.mixed.slot 'slot'
		empty then break
		full(mutates inner) then drainInner(inner)
	end 'slot'
	for mutates inner in tray.mixed.inners 'inners'
		for r in inner.a.drain() 'a'
			r.fin()
		end 'a'
	end 'inners'
	for r in tray.mixed.a.drain() 'a'
		r.fin()
	end 'a'
	tray.mixed = Mixed.create(2)
end 'ofMixed'

function main() returns ExitCode
	var room = Room.create(1)
	ofBooks(room)
	room.shelf.book.shut()
	finAll(room.shelf.loose)
	var tray = Tray.create(1)
	ofMixed(tray)
	match consumes tray.mixed.slot 'slot'
		empty then break
		full(inner) then finAll(inner.a)
	end 'slot'
	finAll(tray.mixed.a)
	for inner in tray.mixed.inners.drain() 'inners'
		finAll(inner.a)
	end 'inners'
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-a-drained-record-that-has-a-destructor-a-union-and-a-collection.maxon:76:2: this assignment drops the value that 'room.shelf.book' holds, but 'Book' cannot be dropped ('Book' has a destructor); a 'Book' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-a-drained-record-that-has-a-destructor-a-union-and-a-collection.maxon:80:2: this assignment drops the value that 'room.shelf.book' holds, but 'Book' cannot be dropped ('Book' has a destructor); a 'Book' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-a-drained-record-that-has-a-destructor-a-union-and-a-collection.maxon:130:2: this assignment drops the value that 'tray.mixed.inners' holds, but 'Array with Inner' cannot be dropped ('Array with Inner' holds 'Inner' as its elements; 'Inner' holds 'Array with Resp' in its field 'a'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/model-linear/error.an-assignment-over-a-field-drops-a-drained-record-that-has-a-destructor-a-union-and-a-collection.maxon:130:2: this assignment drops the value that 'tray.mixed.slot' holds, but 'Slot' cannot be dropped ('Slot' holds 'Inner' in the payload 'inner' of its case 'full'; 'Inner' holds 'Array with Resp' in its field 'a'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor); a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-method-an-extension-adds-to-the-owner-is-called-on-it -->
<!-- tier: stdlib -->
An extension of the service owner adds `pong`, which reads the owner without ending its service.
The built-in name is the library tiers' to write (E3185), so the program is in one.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Pings
	function pong()
end 'Pings'

extension __ServiceOwner implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceOwner'

function main() returns ExitCode
	let q = spawn Quiet.create()
	q.pong()
	q.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
pong
fin owner
done
```
```exitcode
0
```

<!-- test: a-method-an-extension-adds-to-the-handle-is-called-on-it -->
<!-- tier: stdlib -->
An extension of the service handle adds `pong`, which a handle in `q.handle` calls.
The built-in name is the library tiers' to write (E3185), so the program is in one.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Pings
	function pong()
end 'Pings'

extension __ServiceHandle implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceHandle'

function main() returns ExitCode
	let q = spawn Quiet.create()
	q.handle.pong()
	q.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
pong
fin owner
done
```
```exitcode
0
```
