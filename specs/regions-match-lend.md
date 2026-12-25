---
feature: regions-match-lend
status: experimental
keywords: [match, payload, borrow, consumes, lend, E3900, E3901, E3102, E3186, E2013]
category: semantics
---

# A match lends its payload to its arm

## Documentation

A `match` over a union borrows its subject, and an arm that binds a payload holds a read-only borrow of it. The binding is
not written through (E2013) and not moved into a `consumes` parameter, a field or a result (E3900, E3901). The matched
variable is not changed or passed `mutates` in that arm, by name, through a method, a function value or an interface
(E3186). An arm that names no binding borrows nothing, so the matched variable is changed there.

`match consumes` takes the subject and hands each payload to its arm as an owned value, which moves once (E3102). A
second name for a union is a move (`let v = u`), so the first name is not matched afterwards, and a conditional in the
subject moves the value it chooses (E3102).

## Tests

<!-- test: a-payload-lent-by-a-match-is-refused-by-a-consumes-parameter -->
`match u` lends the payload `o` to its arm: `o` is borrowed from `u`, which still holds it, so the arm cannot hand it to a `consumes` parameter.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx)
	m1(y Bx)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
	print("took {b.n}\n")
end 'takeB'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb)
	match u 'x'
		m0(xa) then print("m0 {xa.n}\n")
		m1(o) then takeB(o)
	end 'x'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:20: 'o' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'o.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-second-name-moves-the-union-so-the-first-cannot-be-matched -->
`let v = u` moves the union into `v`, so `u` is no longer there to match. Each arm that hands its lent payload to a `consumes` parameter is refused as well.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx)
	m1(y Bx)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
	print("took {b.n}\n")
end 'takeB'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb)
	let v = u
	match u 'a'
		m0(xa) then print("m0 {xa.n}\n")
		m1(oa) then takeB(oa)
	end 'a'
	match v 'b'
		m0(xb) then print("m0 {xb.n}\n")
		m1(ob) then takeB(ob)
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:8: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:27:21: 'oa' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'oa.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:31:21: 'ob' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'ob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-call-that-keeps-a-union-in-a-holder-moves-it -->
`keepU` takes the union `consumes` and stores it in a holder, so `u` is moved and the `match` over it is refused. The arm that hands its payload to `takeB` is refused as it is in the first case.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx)
	m1(y Bx)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hs
	var k as Mx

	static function create(consumes k Mx) returns Self
		return Self{k: k}
	end 'create'
end 'Hs'

function takeB(consumes b Bx)
	print("took {b.n}\n")
end 'takeB'

function keepU(consumes u Mx, mutates h Hs)
	h.k = u
end 'keepU'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb)
	var h = Hs.create(Mx.m0(Bx.create(0)))
	keepU(u, h: h)
	match u 'a'
		m0(xa) then print("m0 {xa.n}\n")
		m1(oa) then takeB(oa)
	end 'a'
	match h.k 'b'
		m0(xb) then print("m0 {xb.n}\n")
		m1(ob) then print("read {ob.n}\n")
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:8: use of moved value 'u': its ownership moved to parameter 'u'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:21: 'oa' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'oa.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-arm-may-not-write-through-the-payload-a-match-lends -->
A payload binding of a `match` is read-only. The arm writes through `oc` over a `let` union, and through `oa` over a parameter that is matched twice, and both writes are refused.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx)
	m1(y Bx)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function show(b Bx)
	print("show {b.n}\n")
end 'show'

function bump(u Mx)
	match u 'a'
		m0(xa) then show(xa)
		m1(oa) then oa.n = 3
	end 'a'
	match u 'b'
		m0(xb) then show(xb)
		m1(ob) then show(ob)
	end 'b'
end 'bump'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb)
	match u 'c'
		m0(xc) then show(xc)
		m1(oc) then oc.n = 4
	end 'c'
	bump(Mx.m1(Bx.create(1)))
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:24:15: 'oa' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = oa.clone()', or change the subject itself instead of a binding of it
error E2013: <fragment>:37:15: 'oc' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = oc.clone()', or change the subject itself instead of a binding of it
```

<!-- test: a-linear-union-hands-its-isolated-payload-over-as-an-owned-value -->
`Mx` holds a linear case, so the `match` consumes it and the `isolated` payload of its other case goes to an `isolated` parameter.

```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Rl)
	m1(y Bk)
end 'Mx'

type Rl
	var code as Tally

	static function create(code Tally) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self, c Tally)
		print("fin {self.code} {c}\n")
	end 'fin'
end 'Rl'

type Bk
	var code as Tally

	static function create(code Tally) returns Self
		return Self{code: code}
	end 'create'
end 'Bk'

function takeI(consumes b Bk)
	print("took {b.code}\n")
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
```stdout
took 1
```
```exitcode
0
```

<!-- test: a-payload-taken-by-a-consuming-match-goes-to-one-consumes-parameter-once -->
`match consumes u` hands `o` over as an owned value, and the first argument moves it, so the second argument `o` is a use of a moved value.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx)
	m1(y Bx)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeTwo(consumes a Bx, consumes b Bx)
	print("two {a.n} {b.n}\n")
end 'takeTwo'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb) as Mx
	match consumes u 'x'
		m0(xa) then print("m0 {xa.n}\n")
		m1(o) then takeTwo(o, b: o)
	end 'x'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:28: use of moved value 'o': its ownership moved to parameter 'a'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-union-held-in-a-box-lends-its-payload-where-an-owned-value-is-wanted -->
A union whose cases carry a second field is held in a box rather than in one word, and the payload `match` lends from it is borrowed all the same, so the arm cannot hand it to a `consumes` parameter.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx, tag Tally)
	m1(y Bx, tag Tally)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeB(consumes b Bx)
	print("took {b.n}\n")
end 'takeB'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb, tag: 1)
	match u 'x'
		m0(xa, _) then print("m0 {xa.n}\n")
		m1(o, _) then takeB(o)
	end 'x'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:23: 'o' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'o.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-payload-of-a-boxed-union-taken-by-a-consuming-match-goes-to-one-consumes-parameter-once -->
The same refusal for a union held in a box: `match consumes u` hands `o` over as an owned value, and the first argument moves it.
```maxon
typealias Tally = int(0 to 1000)

union Mx
	m0(x Bx, tag Tally)
	m1(y Bx, tag Tally)
end 'Mx'

type Bx
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeTwo(consumes a Bx, consumes b Bx)
	print("two {a.n} {b.n}\n")
end 'takeTwo'

function main() returns ExitCode
	let rb = Bx.create(5) as Bx
	let u = Mx.m1(rb, tag: 1) as Mx
	match consumes u 'x'
		m0(xa, _) then print("m0 {xa.n}\n")
		m1(o, _) then takeTwo(o, b: o)
	end 'x'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:31: use of moved value 'o': its ownership moved to parameter 'a'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-writing-lend-of-the-matched-variable-beside-an-arm-binding-is-refused -->
The arm of `match uV` binds `tV` and passes `uV` and `tV` to `both`, which changes them. `uV` is borrowed by the binding, and a binding of a match is read-only. The write through `x` inside `both` is refused the same way.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function both(mutates u Ut, mutates t Tk)
	t.n = 4
	match u 'inner'
		none then print("none\n")
		have(x) then x.n = 5
	end 'inner'
end 'both'

function main() returns ExitCode
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then both(uV, t: tV)
	end 'outer'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-is-refused.maxon:21:16: 'x.n' cannot be changed because 'x' is bound without 'mutates', which only reads the payload; write 'mutates x' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-is-refused.maxon:29:22: 'uV' is borrowed by a binding of an enclosing match on 'uV'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-is-refused.maxon:29:29: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
```

<!-- test: a-writing-lend-of-the-matched-variable-as-the-receiver-beside-an-arm-binding-is-refused -->
The arm binds `tV` and calls `both` on `uV`, a method that changes its receiver and its argument. `uV` is borrowed by the binding, and `tV` is part of it, so both are refused; the write through `x` inside `both` is refused as a write through a binding.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)

	function both(mutates self, mutates t Tk)
		t.n = 4
		match self 'inner'
			none then print("none\n")
			have(x) then x.n = 5
		end 'inner'
	end 'both'
end 'Ut'

function main() returns ExitCode
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then uV.both(tV)
	end 'outer'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-as-the-receiver-beside-an-arm-binding-is-refused.maxon:20:17: 'x.n' cannot be changed because 'x' is bound without 'mutates', which only reads the payload; write 'mutates x' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-as-the-receiver-beside-an-arm-binding-is-refused.maxon:29:17: 'uV' is borrowed by a binding of an enclosing match on 'uV'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-as-the-receiver-beside-an-arm-binding-is-refused.maxon:29:25: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
```

<!-- test: a-writing-lend-of-the-matched-variable-beside-an-arm-binding-that-is-the-receiver-is-refused -->
The arm calls `absorb` on its binding `tV` and passes `uV`, the matched variable, to be changed. The binding is read-only and `uV` is borrowed by it, so both are refused.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function absorb(mutates self, mutates u Ut)
		self.n = 4
		match u 'inner'
			none then print("none\n")
			have(x) then x.n = 5
		end 'inner'
	end 'absorb'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function main() returns ExitCode
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then tV.absorb(uV)
	end 'outer'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-that-is-the-receiver-is-refused.maxon:15:17: 'x.n' cannot be changed because 'x' is bound without 'mutates', which only reads the payload; write 'mutates x' in the pattern to change the payload in place
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-that-is-the-receiver-is-refused.maxon:29:17: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E3186: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-an-arm-binding-that-is-the-receiver-is-refused.maxon:29:27: 'uV' is borrowed by a binding of an enclosing match on 'uV'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-by-reference-pass-of-the-matched-variable-to-a-function-value-in-a-binding-arm-is-refused -->
`f` is a function value over `both`, and the arm that binds `tV` passes `uV` to it `mutates`. A call through a function value borrows its arguments as a call by name does, so `uV` is refused while the binding borrows it.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function both(mutates u Ut, t Tk)
	match u 'inner'
		none then print("none\n")
		have(x) then x.n = 5
	end 'inner'
	print("{t.n}\n")
end 'both'

typealias BothFn = function(mutates Ut, Tk)

function main() returns ExitCode
	let f = both as BothFn
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then f(uV, tV)
	end 'outer'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-by-reference-pass-of-the-matched-variable-to-a-function-value-in-a-binding-arm-is-refused.maxon:20:16: 'x.n' cannot be changed because 'x' is bound without 'mutates', which only reads the payload; write 'mutates x' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-by-reference-pass-of-the-matched-variable-to-a-function-value-in-a-binding-arm-is-refused.maxon:32:19: 'uV' is borrowed by a binding of an enclosing match on 'uV'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-read-only-lend-of-the-matched-variable-as-the-receiver-beside-an-arm-binding-is-accepted -->
`total` only reads `self` and `t`.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function plus(u Ut) returns Num
		return match u 'inner'
			none gives self.n
			have(x) gives try self.n + x.n otherwise panic("out of range")
		end 'inner'
	end 'plus'
end 'Tk'

union Ut
	none
	have(t Tk)

	function total(t Tk) returns Num
		return match self 'inner'
			none gives t.n
			have(x) gives try t.n + x.n otherwise panic("out of range")
		end 'inner'
	end 'total'
end 'Ut'

function main() returns ExitCode
	let uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then print("{uV.total(tV)} {tV.plus(uV)}\n")
	end 'outer'
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: a-read-only-lend-of-the-matched-variable-to-a-function-value-beside-an-arm-binding-is-accepted -->
`SumFn` declares no parameter `mutable`, so a call through `f` only reads `uV` and `tV`.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function sum(u Ut, t Tk) returns Num
	return match u 'inner'
		none gives t.n
		have(x) gives try t.n + x.n otherwise panic("out of range")
	end 'inner'
end 'sum'

typealias SumFn = function(Ut, Tk) returns Num

function main() returns ExitCode
	let f = sum as SumFn
	let uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then print("{f(uV, tV)}\n")
	end 'outer'
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-by-reference-pass-of-the-matched-variable-to-an-interface-method-in-a-binding-arm-is-refused -->
`w` is an interface value, and the arm that binds `tV` passes `uV` to its method `mutates`. A call through an interface borrows its arguments as a call by name does, so `uV` is refused while the binding borrows it.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

interface Both
	function both(mutates u Ut, t Tk)
end 'Both'

type W implements Both
	var k as Num

	static function create() returns Self
		return Self{k: 0}
	end 'create'

	function both(mutates u Ut, t Tk)
		match u 'inner'
			none then print("none\n")
			have(x) then x.n = 5
		end 'inner'
		print("{t.n}\n")
	end 'both'
end 'W'

function run(w Both)
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then w.both(uV, t: tV)
	end 'outer'
end 'run'

function main() returns ExitCode
	run(W.create())
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-by-reference-pass-of-the-matched-variable-to-an-interface-method-in-a-binding-arm-is-refused.maxon:31:17: 'x.n' cannot be changed because 'x' is bound without 'mutates', which only reads the payload; write 'mutates x' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-by-reference-pass-of-the-matched-variable-to-an-interface-method-in-a-binding-arm-is-refused.maxon:41:24: 'uV' is borrowed by a binding of an enclosing match on 'uV'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-read-only-lend-of-the-matched-variable-to-an-interface-method-beside-an-arm-binding-is-accepted -->
`Sums.total` declares no parameter `mutable`, so a call through the interface value `w` only reads `uV` and `tV`.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

interface Sums
	function total(u Ut, t Tk) returns Num
end 'Sums'

type W implements Sums
	var k as Num

	static function create() returns Self
		return Self{k: 0}
	end 'create'

	function total(u Ut, t Tk) returns Num
		return match u 'inner'
			none gives try self.k + t.n otherwise panic("out of range")
			have(x) gives try self.k + t.n + x.n otherwise panic("out of range")
		end 'inner'
	end 'total'
end 'W'

function run(w Sums)
	let uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then print("{w.total(uV, t: tV)}\n")
	end 'outer'
end 'run'

function main() returns ExitCode
	run(W.create())
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-writing-lend-of-the-matched-variable-in-an-arm-that-names-no-binding-is-accepted -->
`poke` takes the matched variable `mutates`, and the arm that names no binding passes `uV` to it. No binding borrows `uV` there, so the call runs and prints the payload.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function poke(mutates u Ut)
	match u 'inner'
		none then print("none\n")
		have(x) then print("{x.n}\n")
	end 'inner'
end 'poke'

function main() returns ExitCode
	var uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have then poke(uV)
	end 'outer'
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-read-only-lend-of-the-matched-variable-beside-an-arm-binding-is-accepted -->
`both` only reads `u` and `t`.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

function both(u Ut, t Tk) returns Num
	let a = t.n
	let b = match u 'inner'
		none gives 0
		have(x) gives x.n
	end 'inner'
	return try a + b otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	let uV = Ut.have(Tk.create(1))
	match uV 'outer'
		none then print("none\n")
		have(tV) then print("{both(uV, t: tV)}\n")
	end 'outer'
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-write-to-another-field-of-the-holder-of-a-matched-field-runs -->
`match h.u` lends the payload `t`, and the arm writes `h.n`, a field of `h` that `t` is not part of. The write runs and `h.n` holds the payload's number.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

type H
	var u as Ut
	var n as Num

	static function create() returns Self
		return Self{u: Ut.have(Tk.create(1)), n: 0}
	end 'create'
end 'H'

function main() returns ExitCode
	var h = H.create()
	match h.u 'arm'
		none then print("none\n")
		have(t) then h.n = t.n
	end 'arm'
	print("{h.n}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: the-holder-of-a-matched-field-passed-to-a-writing-parameter-in-the-arm-that-lends-it-is-refused -->
`bump` takes `h` `mutates`, and the arm of `match h.u` that binds `t` passes it. `h` holds the matched field, so the binding borrows it and the call is refused.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Ut
	none
	have(t Tk)
end 'Ut'

type H
	var u as Ut
	var n as Num

	static function create() returns Self
		return Self{u: Ut.have(Tk.create(1)), n: 0}
	end 'create'
end 'H'

function bump(mutates h H)
	h.n = try h.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var h = H.create()
	match h.u 'arm'
		none then print("none\n")
		have(t) then bump(h)
	end 'arm'
	print("{h.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:34:21: 'h' is borrowed by a binding of an enclosing match on 'h.u'; 'Ut' cannot be copied ('Ut' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-union-matched-by-consume-ends-its-payload-in-the-arm -->
`match consumes u` hands the payload `o` to `sink`, which ends it once: the destructor runs once and prints the payload's number.
```maxon
typealias Num = int(i64.min to i64.max)

union Iq7
	i0
	i1(w Lw7)
end 'Iq7'

type Bx7
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx7'

type Lw7
	var keep as Bx7

	static function create(consumes keep Bx7) returns Self
		return Self{keep: keep}
	end 'create'

	function fin(destructs self)
		print("fin {self.keep.n}\n")
	end 'fin'
end 'Lw7'

function mk() returns Lw7
	return Lw7.create(Bx7.create(4))
end 'mk'

function sink(consumes o Lw7)
	o.fin()
end 'sink'

function main() returns ExitCode
	let u = Iq7.i1(mk()) as Iq7
	match consumes u 'x1'
		i0 then break
		i1(o) then sink(o)
	end 'x1'
	return 0
end 'main'
```
```stdout
fin 4
```
```exitcode
0
```

<!-- test: a-discard-of-a-local-after-a-consuming-match-is-refused -->
The consuming match ends the payload of `u` in its arm. `_ = h` after it discards a plain local that lives on to the end of its scope, which does nothing, so it is refused.
```maxon
typealias Num = int(i64.min to i64.max)

union Iq7
	i0
	i1(w Lw7)
end 'Iq7'

type Bx7
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx7'

type Lw7
	var keep as Bx7

	static function create(consumes keep Bx7) returns Self
		return Self{keep: keep}
	end 'create'

	function fin(destructs self)
		print("fin {self.keep.n}\n")
	end 'fin'
end 'Lw7'

function mk() returns Lw7
	return Lw7.create(Bx7.create(4))
end 'mk'

function sink(consumes o Lw7)
	o.fin()
end 'sink'

function main() returns ExitCode
	let h = Bx7.create(0)
	let u = Iq7.i1(mk()) as Iq7
	match consumes u 'x1'
		i0 then break
		i1(o) then sink(o)
	end 'x1'
	_ = h
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:44:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```

<!-- test: an-arm-that-binds-no-isolated-payload-writes-outer-data -->
The `have` arm covers a case with an `isolated` payload and binds nothing, so it opens no window and `o` stays writable.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

union Iu
	none
	have(b Bx)
end 'Iu'

type Holder
	var u as Iu
	var n as Num

	static function create() returns Self
		return Self{u: Iu.have(Bx.create(1)), n: 0}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	var o = Bx.create(0)
	match h.u 'm'
		none then o.n = 1
		have then o.n = 5
	end 'm'
	print("{o.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: an-arm-that-binds-no-isolated-payload-writes-the-root-it-matches-through -->
`match h.u` lends nothing to an arm that binds no payload, so `h` stays writable there.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

union Iu
	none
	have(b Bx)
end 'Iu'

type Holder
	var u as Iu
	var n as Num

	static function create() returns Self
		return Self{u: Iu.have(Bx.create(1)), n: 0}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	match h.u 'r'
		none then h.n = 1
		have then h.n = 7
	end 'r'
	print("{h.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-write-to-a-local-in-an-arm-that-binds-the-payload-of-a-matched-field-runs -->
`match h.u` lends `b` to the arm, and the arm writes `o`, a local that the payload is not part of. The match does not borrow `o`, so the write runs and `o.n` is 5.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

union Iu
	none
	have(b Bx)
end 'Iu'

type Holder
	var u as Iu
	var n as Num

	static function create() returns Self
		return Self{u: Iu.have(Bx.create(1)), n: 0}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	var o = Bx.create(0)
	match h.u 'm'
		none then o.n = 1
		have(b) then o.n = 5
	end 'm'
	print("{o.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-consumed-union-hands-its-lone-payload-to-a-send -->
`match consumes h` hands the payload `d` to a send as an owned value, and the service keeps and writes it. Each of 200 laps compares what the service kept with what was sent, and the program prints `ok`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Data
	var n as Integer
	var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "data {n}"}
	end 'create'
end 'Data'

union Holder
	empty
	full(d Data)
end 'Holder'

service Keeper has stopPolicy Drain
	var kept as Data

	static function create() returns Self
		return Self{kept: Data.create(0)}
	end 'create'

	export function take(mutates self, consumes d Data) returns Integer
		self.kept = d
		self.kept.n = try self.kept.n + 100 otherwise panic("out of range")
		return self.kept.n
	end 'take'

	export function peek() returns String
		return "{self.kept.label} {self.kept.n}"
	end 'peek'
end 'Keeper'

function hand(svc Keeper.handle, n Integer) returns Integer
	let h = Holder.full(Data.create(n)) as Holder
	var got = 0 as Integer
	match consumes h 'k'
		empty then got = 0
		full(d) then got = try await svc.take(d) otherwise 0
	end 'k'
	return got
end 'hand'

function main() returns ExitCode
	let svc = spawn Keeper.create()
	for i in 1 to 200 'each'
		let got = hand(svc, n: i)
		let seen = try await svc.peek() otherwise ""
		if seen != "data {i} {got}" 'wrong'
			print("mismatch at {i}: {seen}\n")
			svc.stop()
			return 1
		end 'wrong'
	end 'each'
	print("ok\n")
	svc.stop()
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: a-conditional-subject-moves-its-roots-so-an-arm-cannot-write-them -->
`(h if h.n == 0 else g)` moves the chosen holder into the subject, so `h` is a moved value in the arm that writes `h.n`.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder is noncopyable
	var slot as Slot
	var n as Count

	static function create(consumes slot Slot, n Count) returns Self
		return Self{slot: slot, n: n}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Slot.held(Token.create(1)), n: 0)
	let g = Holder.create(Slot.empty, n: 0)
	match (h if h.n == 0 else g).slot 'which'
		empty then h.n = 5
		held then break
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:14: use of moved value 'h': its ownership moved to the result of a conditional or match
```

<!-- test: a-root-of-a-conditional-subject-is-assigned-in-an-arm -->
The `match` owns the value the conditional chose, so `first` is assigned again in the arm that names no binding. The program prints nothing and exits 0.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function pick(pickFirst bool) returns ExitCode
	var first = Slot.held(Box.create(1))
	let second = Slot.empty
	match (first if pickFirst else second) 'which'
		empty then break
		held then first = Slot.empty
	end 'which'
	return 0
end 'pick'

function main() returns ExitCode
	return pick(true)
end 'main'
```
```exitcode
0
```

<!-- test: an-arm-that-binds-nothing-may-move-the-matched-variable -->
A bare `match` guards its variable only in an arm that binds a payload (ruling 45): the `empty` arm hands `s` to a call that keeps it.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

function passOn(consumes s Slot) returns Slot
	return s
end 'passOn'

function count(s Slot) returns Count
	return match s 'c'
		empty gives 7
		held(t) gives t.n
	end 'c'
end 'count'

function main() returns ExitCode
	let s = Slot.empty
	var total = 0 as Count
	match s 'which'
		empty then total = count(passOn(s))
		held(t) then total = t.n
	end 'which'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: an-arm-that-binds-a-payload-may-not-reassign-the-matched-variable -->
The `held(b)` arm binds a payload of `s`, so `s` is borrowed there and the assignment to `s` is refused.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function main() returns ExitCode
	var s = Slot.held(Box.create(1))
	match s 'which'
		empty then break
		held(b) then s = Slot.held(Box.create(try b.n + 1 otherwise panic("out of range")))
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-match-lend/an-arm-that-binds-a-payload-may-not-reassign-the-matched-variable.maxon:21:16: 's' is borrowed by a binding of an enclosing match on 's'; match on a copy: 's.clone()', or change it after the match
```

<!-- test: an-arm-that-binds-a-payload-may-not-pass-the-matched-variable-mutates -->
`refill` may replace `s`, and the `held(b)` arm binds a payload that `s` holds, so `s` is borrowed in that arm and is not passed `mutates` there.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function refill(mutates s Slot, n Count)
	s = Slot.held(Box.create(n))
end 'refill'

function main() returns ExitCode
	var s = Slot.held(Box.create(1))
	match s 'which'
		empty then break
		held(b) then refill(s, n: b.n)
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-match-lend/an-arm-that-binds-a-payload-may-not-pass-the-matched-variable-mutates.maxon:25:23: 's' is borrowed by a binding of an enclosing match on 's'; match on a copy: 's.clone()', or change it after the match
```

<!-- test: an-arm-that-binds-a-plain-payload-writes-a-field-of-the-matched-root -->
The `plain(n)` arm binds a plain payload, so `h` stays put but stays writable: only an arm that binds a unique or isolated payload makes it read-only.
```maxon
typealias Num = int(i64.min to i64.max)

type Token is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Mixed
	none
	plain(n Num)
	owned(t Token)
end 'Mixed'

type Holder is noncopyable
	var u as Mixed
	var n as Num

	static function create(consumes u Mixed) returns Self
		return Self{u: u, n: 0}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Mixed.plain(5))
	match h.u 'which'
		none then break
		plain(n) then h.n = n
		owned then break
	end 'which'
	print("{h.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-writing-lend-of-the-matched-variable-beside-a-binding-path-is-refused -->
The statement names the arm's binding `t` as the root of `t.n`, and `clear` takes `s` `mutates`: `s` is borrowed by the binding, so the call is refused. The write through `t` inside `clear` is refused as a write through a binding.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

function clear(mutates s Slot, k Count)
	match s 'c'
		empty then break
		held(t) then t.n = k
	end 'c'
end 'clear'

function main() returns ExitCode
	var s = Slot.held(Token.create(1))
	match s 'which'
		empty then break
		held(t) then clear(s, k: t.n)
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-a-binding-path-is-refused.maxon:20:16: 't.n' cannot be changed because 't' is bound without 'mutates', which only reads the payload; write 'mutates t' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-a-binding-path-is-refused.maxon:28:22: 's' is borrowed by a binding of an enclosing match on 's'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-match-over-a-plain-union-leaves-the-variable-readable-in-an-arm -->
A `match` borrows its subject, so `s` is read again in the arm that binds nothing: `peek(s)` reads the payload and the program prints 3.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function peek(s Slot) returns Count
	return match s 'p'
		empty gives 0
		held(b) gives b.n
	end 'p'
end 'peek'

function main() returns ExitCode
	let s = Slot.held(Box.create(3)) as Slot
	match s 'which'
		empty then break
		held then print("{peek(s)}\n")
	end 'which'
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-lending-match-leaves-a-plain-union-readable -->
A `match` on a plain union lends and never consumes it, so a second `match` reads it again.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function main() returns ExitCode
	let s = Slot.held(Box.create(3))
	var total = 0 as Count
	match s 'first'
		empty then break
		held(b) then total = b.n
	end 'first'
	match s 'second'
		empty then break
		held(b) then total = try total + b.n otherwise panic("out of range")
	end 'second'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: a-consumed-isolated-unions-lone-unique-payload-goes-to-an-isolated-parameter -->
The bare `match` consumes the `isolated` variable, so its lone unique payload is owned and goes to an `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

function take(consumes t Token) returns Count
	return t.n
end 'take'

function main() returns ExitCode
	let s = Slot.held(Token.create(5)) as Slot
	match consumes s 'which'
		empty then break
		held(t) then print("{take(t)}\n")
	end 'which'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: a-consumed-isolated-var-refilled-on-every-path-is-matched-again -->
The first `match` consumes `s`; both branches refill it before the second `match` consumes it again (ruling 33's W2).
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function take(consumes b Box) returns Count
	return b.n
end 'take'

function main() returns ExitCode
	var s = Slot.held(Box.create(3)) as Slot
	var total = 0 as Count
	if total == 0 'refill'
		match s 'first'
			empty then break
			held(b) then total = take(b.clone())
		end 'first'
		s = Slot.empty
	end 'refill' else 'other'
		s = Slot.empty
	end 'other'
	match s 'second'
		empty then break
		held(b) then total = try total + take(b.clone()) otherwise panic("out of range")
	end 'second'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-consumed-isolated-union-falls-through-into-a-payload-free-arm -->
The bare `match` consumes `p` once: the `full` arm releases it and falls through, and the `empty` arm, entered either way, releases nothing more.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Pack
	empty
	full(b Box, label String)
end 'Pack'

function fromFull(n Count) returns Count
	let p = Pack.full(Box.create(n), label: "full") as Pack
	var total = 0 as Count
	match p 'which'
		full(b, _) then total = b.n and fallthrough
		empty then total = try total + 1 otherwise panic("out of range")
	end 'which'
	return total
end 'fromFull'

function fromEmpty() returns Count
	let p = Pack.empty as Pack
	var total = 0 as Count
	match p 'which'
		full(b, _) then total = b.n and fallthrough
		empty then total = try total + 1 otherwise panic("out of range")
	end 'which'
	return total
end 'fromEmpty'

function main() returns ExitCode
	print("{fromFull(3)} {fromEmpty()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 1
```

<!-- test: a-writing-lend-of-the-matched-variable-beside-a-binding-in-a-gives-arm-is-refused -->
The `gives` arm's call names the arm's binding `t` as the root of `t.n`, and `bump` takes `s` `mutates`, so the call is refused while `t` borrows `s`. The write through `t` inside `bump` is refused as a write through a binding.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

function bump(mutates s Slot, k Count) returns Count
	match s 'c'
		empty then break
		held(t) then t.n = k
	end 'c'
	return k
end 'bump'

function main() returns ExitCode
	var s = Slot.held(Token.create(1))
	let total = match s 'which'
		empty gives 0
		held(t) gives bump(s, k: t.n)
	end 'which'
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-a-binding-in-a-gives-arm-is-refused.maxon:20:16: 't.n' cannot be changed because 't' is bound without 'mutates', which only reads the payload; write 'mutates t' in the pattern to change the payload in place
error E3186: specs/regions-match-lend/a-writing-lend-of-the-matched-variable-beside-a-binding-in-a-gives-arm-is-refused.maxon:29:22: 's' is borrowed by a binding of an enclosing match on 's'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-consumed-isolated-union-from-a-co-owned-holder-releases-its-payloads-once -->
Each bare `match` consumes an `isolated` union this frame may not own alone: a call's result, a word union from a call, and an `isolated` parameter. The payload is retained out of the box and the box is released at the arm's head, so the `_` payload goes with the box.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Pack
	empty
	full(b Box, label String)
end 'Pack'

union Slot
	empty
	held(b Box)
end 'Slot'

function makePack(n Count) returns Pack
	return Pack.full(Box.create(n), label: "pack {n}")
end 'makePack'

function makeSlot(n Count) returns Slot
	return Slot.held(Box.create(n))
end 'makeSlot'

function openPack(consumes p Pack) returns Count
	return match p 'm'
		empty gives 0
		full(b, _) gives b.n
	end 'm'
end 'openPack'

function main() returns ExitCode
	var total = 0 as Count
	match makePack(1) 'fromACall'
		empty then break
		full(b, label) then print("{label} {b.n}\n")
	end 'fromACall'
	match makeSlot(2) 'aWord'
		empty then break
		held(b) then total = total + b.n
	end 'aWord'
	let p = Pack.full(Box.create(4), label: "four") as Pack
	total = try total + openPack(p) otherwise panic("out of range")
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pack 1 1
6
```

<!-- test: a-consumed-isolated-message-parameter-releases-its-payloads-once -->
The message's bare `match` consumes its `isolated` parameter and hands the managed payload over; the `_` payload goes with the box.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Pack
	empty
	full(b Box, label String)
end 'Pack'

service Opener has stopPolicy Drain
	var opened as Count

	static function create() returns Self
		return Self{opened: 0}
	end 'create'

	export function open(mutates self, consumes p Pack) returns Count
		self.opened = try self.opened + 1 otherwise panic("out of range")
		return match p 'm'
			empty gives 0
			full(b, _) gives b.n
		end 'm'
	end 'open'
end 'Opener'

function main() returns ExitCode
	let o = spawn Opener.create()
	var total = 0 as Count
	for i in 1 to 3 'each'
		total = try total + (try await o.open(Pack.full(Box.create(i), label: "pack")) otherwise 0) otherwise panic("out of range")
	end 'each'
	print("{total}\n")
	o.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: a-tuple-rebind-of-a-root-of-a-conditional-subject-runs -->
A tuple assignment rebinds `first` as a plain assignment does. The `match` owns the value the conditional chose, so the rebind runs and `pick` answers 1.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function pick(pickFirst bool) returns Count
	var first = Slot.held(Box.create(1))
	var n = 0 as Count
	let second = Slot.empty
	match (first if pickFirst else second) 'which'
		empty then break
		held then (first, n) = (Slot.empty, 1)
	end 'which'
	return n
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-mutates-pass-of-a-root-of-a-conditional-subject-is-refused -->
The conditional moves `first` into the subject, so passing `first` to `clear` in the arm is a use of a moved value.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function clear(mutates s Slot)
	s = Slot.empty
end 'clear'

function pick(pickFirst bool) returns Count
	var first = Slot.held(Box.create(1))
	let second = Slot.empty
	match (first if pickFirst else second) 'which'
		empty then break
		held then clear(first)
	end 'which'
	return 0
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:19: use of moved value 'first': its ownership moved to the result of a conditional or match
```

<!-- test: a-match-in-a-loop-reads-its-union-on-every-lap -->
A `match` borrows `s`, so each lap reads it again. Two laps add the payload twice and the program prints 6.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function main() returns ExitCode
	let s = Slot.held(Box.create(3))
	var total = 0 as Count
	for _ in 0 upto 2 'lap'
		match s 'which'
			empty then break
			held(b) then total = try total + b.n otherwise panic("out of range")
		end 'which'
	end 'lap'
	print("{total}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: error.a-match-read-again-through-an-earlier-closure-is-a-read-of-a-moved-value -->
The closure made before the `match` reads `s` without the text naming `s` after the `match`, and the closure owns what it captures, so the `match` reads a moved value.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function count(s Slot) returns Count
	return match s 'p'
		empty gives 0
		held(b) gives b.n
	end 'p'
end 'count'

function main() returns ExitCode
	let s = Slot.held(Box.create(3))
	let peek = function() gives count(s)
	var total = 0 as Count
	match s 'which'
		empty then break
		held(b) then total = b.n
	end 'which'
	print("{total + peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-match-lend/error.a-match-read-again-through-an-earlier-closure-is-a-read-of-a-moved-value.maxon:28:8: use of moved value 's': its ownership moved to the closure that captures it; copy what the closure reads of 's' into a 'let' before it and capture that, or make the closure in a function that is lent 's' by a parameter, which the closure borrows
```

<!-- test: a-matched-variable-is-not-sent-from-a-binding-arm -->
`u` is borrowed by the binding of its `match`, so it is not the argument of a send in that arm.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	let s = spawn Taker.create()
	var got = 0 as Count
	match u 'm'
		empty then break
		held(t) then got = try await s.take(u) otherwise 0
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:40:39: 'u' is borrowed by a binding of an enclosing match on 'u'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-matched-variable-is-sent-from-an-arm-that-binds-nothing -->
The matched variable `u` is `empty`, so the arm that binds nothing runs and sends `u` to a service. The service reads it and answers 0, which replaces the 7 `got` held, and the program prints 0.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	let u = Slot.empty
	let s = spawn Taker.create()
	var got = 7 as Count
	match u 'm'
		empty then got = try await s.take(u) otherwise 0
		held(t) then got = t.n
	end 'm'
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: a-matched-variable-is-not-a-spawn-argument -->
`u` is borrowed by the binding `t` of its `match`, so it is not a `spawn` factory's argument in that arm.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return match self.u 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
	end 'peek'
end 'Keeper'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	var k = spawn Keeper.create(Slot.empty)
	match u 'm'
		empty then break
		held(t) then k = spawn Keeper.create(u)
	end 'm'
	print("{try await k.peek() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:37:40: 'u' is borrowed by a binding of an enclosing match on 'u'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-call-result-that-borrows-the-matched-variable-is-not-sent -->
`idSlot` answers a place it borrows from `u`, not a value of its own, so its result is not what a send takes.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	let s = spawn Taker.create()
	var got = 0 as Count
	match u 'm'
		empty then got = try await s.take(idSlot(u)) otherwise 0
		held(t) then got = t.n
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:43:37: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 's'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: a-call-result-that-borrows-the-matched-variable-is-not-sent-from-a-binding-arm -->
The arm binds a payload and sends `idSlot(u)`, a place borrowed from `u`, so the result is not what a send takes.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	var u = Slot.held(Token.create(1))
	let s = spawn Taker.create()
	var got = 0 as Count
	match u 'm'
		empty then break
		held(t) then got = try await s.take(idSlot(u)) otherwise 0
	end 'm'
	u = Slot.empty
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:44:39: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 's'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: an-element-read-subject-holds-its-container -->
The arm that binds the element sends `a` in a message, which would move it while the binding borrows it, so the send is refused.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeAll(mutates self, a Slots) returns Count
		self.taken = try self.taken + (a.count() as Count) otherwise panic("out of range")
		return self.taken
	end 'takeAll'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let s = spawn Taker.create()
	var got = 0 as Count
	match a.get(0) 'm'
		empty then break
		held(t) then got = try (try await s.takeAll(a) otherwise 0) + t.n otherwise panic("out of range")
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:39:47: 'a' is borrowed by a binding of an enclosing match on 'a'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: an-element-popped-in-an-arm-that-binds-nothing-is-sent -->
The arm of `match a.get(0)` names no binding, so `a.pop()` takes the element out of `a` and the send carries it. The service adds its number and the program prints 2.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let s = spawn Taker.create()
	var got = 0 as Count
	match a.get(0) 'm'
		empty then break
		held then got = try await s.take(a.pop()) otherwise 0
	end 'm'
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-field-exchanged-out-of-a-matched-field-is-sent -->
The arm of `match h.u` names no binding, so `exchange(h.u, value: Slot.empty)` takes the payload out of the field and the send carries it. The program prints 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(1)))
	let s = spawn Taker.create()
	var got = 0 as Count
	match h.u 'm'
		empty then break
		held then got = try await s.take(exchange(h.u, value: Slot.empty)) otherwise 0
	end 'm'
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: an-element-popped-in-an-arm-that-binds-nothing-is-the-argument-of-a-spawn -->
The arm of `match a.get(0)` that binds nothing gives a spawn whose factory takes the element `a.pop()` removes, and the other arm gives a spawn of an empty slot. The `match` is an expression, so the one owner `k` is bound once and ended after the call. The element leaves `a` into the service, and the program prints its number, 2.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return match self.u 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
	end 'peek'
end 'Keeper'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let k = match a.get(0) 'm'
		empty gives spawn Keeper.create(Slot.empty)
		held gives spawn Keeper.create(a.pop())
	end 'm'
	print("{try await k.peek() otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: an-element-popped-in-an-arm-is-the-reply-of-a-message -->
The arm of `match a.get(0)` names no binding, so `a.pop()` takes the element out of `a` and the message returns it to its sender. The program prints its number, 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Vault has stopPolicy Drain
	var served as Count

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function give(mutates self) returns Slot
		var a = Slots.create(0)
		a.push(Slot.held(Token.create(1)))
		self.served = try self.served + 1 otherwise panic("out of range")
		match a.get(0) 'm'
			empty then break
			held then return a.pop()
		end 'm'
		return Slot.empty
	end 'give'
end 'Vault'

function main() returns ExitCode
	let v = spawn Vault.create()
	let r = try await v.give() otherwise Slot.empty
	let n = match r 'r'
		empty gives 0
		held(t) gives t.n
	end 'r'
	print("{n}\n")
	v.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-value-popped-in-an-arm-that-binds-nothing-goes-to-a-consumes-parameter -->
The arm of `match a.get(0)` names no binding, so `a.pop()` takes the element out of `a` and `isoSlot` consumes it. The program prints the payload's number.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

function isoSlot(consumes x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'isoSlot'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	var got = 0 as Count
	match a.get(0) 'm'
		empty then break
		held then got = isoSlot(a.pop())
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-field-exchanged-out-of-a-matched-field-is-the-reply-of-a-message -->
The arm of `match h.u` names no binding, so `exchange(h.u, value: Slot.empty)` takes the payload out of the field and the message returns it to its sender. The program prints its number, 1.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

service Vault has stopPolicy Drain
	var served as Count

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function give(mutates self) returns Slot
		var h = Holder.create(Slot.held(Box.create(1)))
		self.served = try self.served + 1 otherwise panic("out of range")
		match h.u 'm'
			empty then break
			held then return exchange(h.u, value: Slot.empty)
		end 'm'
		return Slot.empty
	end 'give'
end 'Vault'

function main() returns ExitCode
	let v = spawn Vault.create()
	let r = try await v.give() otherwise panic("gone")
	let n = match r 'r'
		empty gives 0
		held(b) gives b.n
	end 'r'
	print("{n}\n")
	v.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-value-exchanged-out-of-a-matched-field-goes-to-a-consumes-parameter -->
The arm of `match h.u` names no binding, so `exchange(h.u, value: Slot.empty)` takes the payload out of the field and `isoSlot` consumes it. The program prints the payload's number.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

function isoSlot(consumes x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(b) gives b.n
	end 'c'
end 'isoSlot'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Box.create(1)))
	var got = 0 as Count
	match h.u 'm'
		empty then break
		held then got = isoSlot(exchange(h.u, value: Slot.empty))
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-call-result-that-borrows-the-matched-variable-is-not-a-spawn-argument -->
`idSlot` answers a place it borrows from `u`, not a value of its own, so its result is not what a `spawn` factory's `consumes` parameter takes.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return match self.u 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
	end 'peek'
end 'Keeper'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	var k = spawn Keeper.create(Slot.empty)
	match u 'm'
		empty then k = spawn Keeper.create(idSlot(u))
		held then break
	end 'm'
	print("{try await k.peek() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:40:38: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'x'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: a-call-result-that-borrows-the-matched-variable-is-not-a-reply -->
`idSlot` answers a place it borrows from `u`, not a value of its own, so a message does not return it to its sender.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Vault has stopPolicy Drain
	var served as Count

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function give(mutates self) returns Slot
		let u = Slot.held(Token.create(1))
		self.served = try self.served + 1 otherwise panic("out of range")
		match u 'm'
			empty then return idSlot(u)
			held then break
		end 'm'
		return Slot.empty
	end 'give'
end 'Vault'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let v = spawn Vault.create()
	let r = try await v.give() otherwise Slot.empty
	let n = match r 'r'
		empty gives 0
		held(t) gives t.n
	end 'r'
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:28:22: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: a-call-result-that-borrows-the-matched-variable-is-not-a-consumes-argument -->
`idSlot` answers a place it borrows from `u`, not a value of its own, so its result is not what `isoSlot`'s `consumes` parameter takes.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

function isoSlot(consumes x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'isoSlot'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	var got = 0 as Count
	match u 'm'
		empty then got = isoSlot(idSlot(u))
		held then break
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:32:28: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'x'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: a-variable-assigned-in-a-fall-through-arm-is-sent-by-the-next-arm -->
The element is `empty`, so the first arm pops it into `r` and falls through to the second arm, which sends `r`. The send answers 0 over the 7 `got` held, and the array is empty after the pop, so the program prints `0 0`.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.empty)
	let s = spawn Taker.create()
	var r = Slot.empty
	var got = 7 as Count
	match a.get(0) 'm'
		empty then r = a.pop() and fallthrough
		held then got = try await s.take(r) otherwise 0
	end 'm'
	print("{got} {a.count()}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
0 0
```
```exitcode
0
```

<!-- test: a-holder-stored-in-a-fall-through-arm-is-sent-by-the-next-arm -->
The element is `empty`, so the first arm pops it into `box` and falls through to the second arm, which sends `box`. The send answers 0 over the 7 `got` held, and the array is empty after the pop, so the program prints `0 0`.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.empty}
	end 'create'
end 'Bag'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeBag(mutates self, b Bag) returns Count
		let weight = match b.item 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + weight otherwise panic("out of range")
		return self.taken
	end 'takeBag'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.empty)
	var box = Bag.create()
	let s = spawn Taker.create()
	var got = 7 as Count
	match a.get(0) 'm'
		empty then box.item = a.pop() and fallthrough
		held then got = try await s.takeBag(box) otherwise 0
	end 'm'
	print("{got} {a.count()}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
0 0
```
```exitcode
0
```

<!-- test: a-tuple-field-moved-into-a-variable-leaves-the-record-unusable-in-an-arm-that-stores-through-it -->
`var (inner, _) = crate.pr` moves the first item out of `crate`, so `crate` is not sent whole in the arm.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.empty}
	end 'create'
end 'Bag'

typealias Pair = (Bag, Count)

type Crate
	var pr as Pair

	static function create() returns Self
		return Self{pr: (Bag.create(), 0)}
	end 'create'
end 'Crate'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeCrate(mutates self, c Crate) returns Count
		let (b, _) = c.pr
		let weight = match b.item 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + weight otherwise panic("out of range")
		return self.taken
	end 'takeCrate'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let crate = Crate.create()
	var (inner, _) = crate.pr
	let s = spawn Taker.create()
	var got = 0 as Count
	match try a.get(0) otherwise panic("one") 'm'
		empty then inner.item = try a.pop() otherwise panic("one") and fallthrough
		held then got = try await s.takeCrate(crate) otherwise 0
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:64:41: 'crate' lost 'crate.pr.0', which was moved into variable 'inner' at line 59, so it cannot be used as a whole; use its other fields, or assign 'crate.pr.0' again first
```

<!-- test: a-tuple-field-moved-into-a-variable-that-is-matched-leaves-the-record-unusable-in-the-arm -->
`let (inner, _) = crate.pr` moves the first item out of `crate`, and the `match` reads `inner.item`, so `crate` is not sent whole in the arm.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.empty}
	end 'create'
end 'Bag'

typealias Pair = (Bag, Count)

type Crate
	var pr as Pair

	static function create() returns Self
		return Self{pr: (Bag.create(), 0)}
	end 'create'
end 'Crate'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeCrate(mutates self, c Crate) returns Count
		let (b, _) = c.pr
		let weight = match b.item 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + weight otherwise panic("out of range")
		return self.taken
	end 'takeCrate'
end 'Taker'

function main() returns ExitCode
	var crate = Crate.create()
	crate.pr.0.item = Slot.held(Token.create(2))
	let (inner, _) = crate.pr
	let s = spawn Taker.create()
	var got = 0 as Count
	match inner.item 'm'
		empty then break
		held then got = try await s.takeCrate(crate) otherwise 0
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:61:41: 'crate' lost 'crate.pr.0', which was moved into variable 'inner' at line 56, so it cannot be used as a whole; use its other fields, or assign 'crate.pr.0' again first
```

<!-- test: a-field-two-holders-down-moved-into-a-variable-leaves-the-outer-record-unusable-in-the-arm -->
`var (inner, _) = shelf.cr.pr` moves an item out of a record two holders below `shelf`, so `shelf` is not sent whole in the arm.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.empty}
	end 'create'
end 'Bag'

typealias Pair = (Bag, Count)

type Crate
	var pr as Pair

	static function create() returns Self
		return Self{pr: (Bag.create(), 0)}
	end 'create'
end 'Crate'

type Shelf
	var cr as Crate

	static function create() returns Self
		return Self{cr: Crate.create()}
	end 'create'
end 'Shelf'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeShelf(mutates self, sh Shelf) returns Count
		let (b, _) = sh.cr.pr
		let weight = match b.item 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + weight otherwise panic("out of range")
		return self.taken
	end 'takeShelf'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let shelf = Shelf.create()
	var (inner, _) = shelf.cr.pr
	let s = spawn Taker.create()
	var got = 0 as Count
	match try a.get(0) otherwise panic("one") 'm'
		empty then inner.item = try a.pop() otherwise panic("one") and fallthrough
		held then got = try await s.takeShelf(shelf) otherwise 0
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:72:41: 'shelf' lost 'shelf.cr.pr.0', which was moved into variable 'inner' at line 67, so it cannot be used as a whole; use its other fields, or assign 'shelf.cr.pr.0' again first
```

<!-- test: a-field-moved-into-a-variable-leaves-its-holder-unusable-in-the-arm -->
`var inner = crate.bag` moves the field out of `crate`, so `take(crate)` in the arm is a use of a value that lost a field.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

typealias Slots = Array with Slot

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.empty}
	end 'create'
end 'Bag'

type Crate
	var bag as Bag
	var n as Count

	static function create() returns Self
		return Self{bag: Bag.create(), n: 3}
	end 'create'
end 'Crate'

function take(consumes c Crate) returns Count
	return c.n
end 'take'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Box.create(2)))
	let crate = Crate.create()
	var inner = crate.bag
	var got = 0 as Count
	match try a.get(0) otherwise panic("one") 'm'
		empty then inner.item = try a.pop() otherwise panic("one") and fallthrough
		held then got = take(crate)
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:48:24: 'crate' lost 'crate.bag', which was moved into variable 'inner' at line 44, so it cannot be used as a whole; use its other fields, or assign 'crate.bag' again first
```

<!-- test: a-field-moved-into-a-variable-that-is-matched-leaves-its-holder-unusable-in-the-arm -->
`let inner = crate.bag` moves the field out of `crate`, and the `match` reads `inner.item`, so `take(crate)` in the arm is a use of a value that lost a field.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

type Bag
	var item as Slot

	static function create() returns Self
		return Self{item: Slot.held(Box.create(2))}
	end 'create'
end 'Bag'

type Crate
	var bag as Bag
	var n as Count

	static function create() returns Self
		return Self{bag: Bag.create(), n: 3}
	end 'create'
end 'Crate'

function take(consumes c Crate) returns Count
	return c.n
end 'take'

function main() returns ExitCode
	let crate = Crate.create()
	let inner = crate.bag
	var got = 0 as Count
	match inner.item 'm'
		empty then break
		held then got = take(crate)
	end 'm'
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:44:24: 'crate' lost 'crate.bag', which was moved into variable 'inner' at line 40, so it cannot be used as a whole; use its other fields, or assign 'crate.bag' again first
```

<!-- test: a-swap-and-a-pop-in-an-arm-that-binds-nothing-are-accepted -->
In an arm that binds no payload, whether it names a payload case (`held then`) or not (`empty then`), `pop` and `swap` on the matched subject stay legal, and what they take out goes on after the `match` (ruling 45.1; ruling 50 point 2).
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Pod
	empty
	held(b Box)
end 'Pod'

type Holder
	var u as Pod

	static function create(consumes u Pod) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

function weigh(x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'weigh'

function pour(consumes x Pod) returns Count
	return match x 'c'
		empty gives 0
		held(b) gives b.n
	end 'c'
end 'pour'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	var h = Holder.create(Pod.empty)
	var popped = Slot.empty
	var moved = Pod.empty as Pod
	match a.get(0) 'p'
		empty then break
		held then popped = a.pop()
	end 'p'
	match h.u 'q'
		empty then moved = exchange(h.u, value: Pod.held(Box.create(3)))
		held then break
	end 'q'
	let first = weigh(popped)
	let second = pour(moved)
	let third = pour(exchange(h.u, value: Pod.empty))
	print("{first} {second} {third}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 0 3
```

<!-- test: an-element-popped-in-an-arm-is-sent-and-the-array-is-assigned-after-the-match -->
The arm of `match a.get(0)` names no binding, so `a.pop()` takes the element out of the `var` `a` and the send carries it. `a` is assigned after the `match`, and the program prints 2.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let s = spawn Taker.create()
	var got = 0 as Count
	match a.get(0) 'm'
		empty then break
		held then got = try await s.take(a.pop()) otherwise 0
	end 'm'
	a = Slots.create(0)
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: an-element-popped-from-a-mutates-parameter-in-an-arm-is-sent -->
`relay` takes the array `mutates`, and the arm of `match a.get(0)` names no binding, so `a.pop()` takes the element out of the parameter and the send carries it. The program prints 2.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

typealias Slots = Array with Slot

function relay(mutates a Slots, s Taker.handle) returns Count
	var got = 0 as Count
	match try a.get(0) otherwise panic("one") 'm'
		empty then break
		held then got = try await s.take(try a.pop() otherwise panic("one")) otherwise 0
	end 'm'
	return got
end 'relay'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let s = spawn Taker.create()
	print("{relay(a, s: s)}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-field-exchanged-out-of-self-in-a-method-is-sent -->
The arm of `match self.u` names no binding, so `exchange(self.u, value: Slot.empty)` takes the payload out of the field of `self` and the send carries it. The program prints 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, s Slot) returns Count
		let n = match s 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
		self.taken = try self.taken + n otherwise panic("out of range")
		return self.taken
	end 'take'
end 'Taker'

type Shelf
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	function relay(mutates self, s Taker.handle) returns Count
		var got = 0 as Count
		match self.u 'm'
			empty then break
			held then got = try await s.take(exchange(self.u, value: Slot.empty)) otherwise 0
		end 'm'
		return got
	end 'relay'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create(Slot.held(Token.create(1)))
	let s = spawn Taker.create()
	print("{shelf.relay(s)}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-field-exchanged-out-of-a-matched-field-is-the-argument-of-a-spawn -->
The arm of `match h.u` that binds nothing gives a spawn whose factory takes what `exchange(h.u, value: Slot.empty)` leaves, and the other arm gives a spawn of an empty slot. The payload leaves the field into the service, and the program prints its number, 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return match self.u 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
	end 'peek'
end 'Keeper'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(1)))
	let k = match h.u 'm'
		empty gives spawn Keeper.create(Slot.empty)
		held gives spawn Keeper.create(exchange(h.u, value: Slot.empty))
	end 'm'
	print("{try await k.peek() otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-value-exchanged-out-of-a-field-goes-to-a-spawn-factory-that-consumes-it -->
`exchange(h.u, value: Slot.empty)` takes the payload out of the field and the `spawn` factory takes it `consumes`. The new service holds it and prints its number.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return match self.u 'c'
			empty gives 0
			held(t) gives t.n
		end 'c'
	end 'peek'
end 'Keeper'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(1)))
	var k = spawn Keeper.create(Slot.empty)
	k.stop()
	k = spawn Keeper.create(exchange(h.u, value: Slot.empty))
	print("{try await k.peek() otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-field-exchanged-out-of-a-matched-field-is-returned-from-a-message-arm -->
The arm of `match h.u` names no binding, so `exchange(h.u, value: Slot.empty)` takes the payload out of the field and the message returns it to its sender. The program prints its number, 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

service Vault has stopPolicy Drain
	var served as Count

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function give(mutates self) returns Slot
		var h = Holder.create(Slot.held(Token.create(1)))
		self.served = try self.served + 1 otherwise panic("out of range")
		match h.u 'm'
			empty then break
			held then return exchange(h.u, value: Slot.empty)
		end 'm'
		return Slot.empty
	end 'give'
end 'Vault'

function main() returns ExitCode
	let v = spawn Vault.create()
	let r = try await v.give() otherwise Slot.empty
	let n = match r 'r'
		empty gives 0
		held(t) gives t.n
	end 'r'
	print("{n}\n")
	v.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-call-subject-leaves-its-argument-assignable-in-an-arm-that-binds-the-payload -->
`match next(v)` lends a value that `next` built, so the `held(x)` arm that reassigns `v` is accepted. The loop runs to the third lap and prints 3.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function next(b Box) returns Slot
	if b.n < 3 'more'
		return Slot.held(Box.create(b.n + 1))
	end 'more'
	return Slot.empty
end 'next'

function main() returns ExitCode
	var v = Box.create(0)
	for _ in 0 upto 5 'lap'
		match next(v) 'm'
			empty then break
			held(x) then v = Box.create(x.n)
		end 'm'
	end 'lap'
	print("{v.n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: an-element-read-subject-holds-its-container-in-an-arm-that-binds-the-payload -->
`match xs.get(i)` lends an element of `xs`, so the `held(b)` arm that binds it may not replace `xs`.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

typealias Slots = Array with Slot

function main() returns ExitCode
	var xs = Slots.create(0)
	xs.push(Slot.held(Box.create(2)))
	let i = 0 as ElementIndex
	match try xs.get(i) otherwise panic("none") 'm'
		empty then break
		held(b) then xs = Slots.create(0)
	end 'm'
	print("{xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:25:16: 'xs' is borrowed by a binding of an enclosing match on 'xs'; match on a copy: '(try xs.get(i) otherwise panic("none")).clone()', or change it after the match
```

<!-- test: a-call-result-bound-before-the-match-leaves-its-argument-free -->
Binding the call's result first (`let r = next(v)`) makes `r` the subject, so `v` is free to be reassigned in the binding arm.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function next(b Box) returns Slot
	if b.n < 3 'more'
		return Slot.held(Box.create(b.n + 1))
	end 'more'
	return Slot.empty
end 'next'

function main() returns ExitCode
	var v = Box.create(0)
	for _ in 0 upto 5 'lap'
		let r = next(v)
		match r 'm'
			empty then break
			held(x) then v = Box.create(x.n)
		end 'm'
	end 'lap'
	print("{v.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-value-type-field-of-the-matched-record-is-sent-from-a-binding-arm -->
A value-type field (`generation`) of the held root `self` is a copy, so a binding arm of `match self.slot` may send it to a service.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function note(mutates self, g Count) returns Count
		self.taken = try self.taken + g otherwise panic("out of range")
		return self.taken
	end 'note'
end 'Taker'

type Shelf
	var slot as Slot
	var generation as Count

	static function create(consumes x Slot) returns Self
		return Self{slot: x, generation: 4}
	end 'create'

	function relay(s Taker.handle) returns Count
		var got = 0 as Count
		match self.slot 'm'
			empty then break
			held(t) then got = try (try await s.note(self.generation) otherwise 0) + t.n otherwise panic("out of range")
		end 'm'
		return got
	end 'relay'
end 'Shelf'

function main() returns ExitCode
	let shelf = Shelf.create(Slot.held(Token.create(1)))
	let s = spawn Taker.create()
	print("{shelf.relay(s)}\n")
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: a-value-type-argument-of-a-call-subject-is-reassigned-in-a-binding-arm -->
`k` is an `int` argument of the call subject, and a value type is never a root (ruling 50 point 4), so the `held(x)` arm reassigns it.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

function next(b Box, step Count) returns Slot
	if step < 3 'more'
		return Slot.held(Box.create(try step + b.n otherwise panic("out of range")))
	end 'more'
	return Slot.empty
end 'next'

function main() returns ExitCode
	let v = Box.create(0)
	var k = 0 as Count
	for _ in 0 upto 5 'lap'
		match next(v, step: k) 'm'
			empty then break
			held(x) then k = try x.n + 1 otherwise panic("out of range")
		end 'm'
	end 'lap'
	print("{k}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-value-type-argument-of-a-call-subject-is-sent-from-a-binding-arm -->
`k` is an `int` argument of the call subject, so it is no root of the `match` and the `held(x)` arm sends it to a service (ruling 50 point 1).
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function note(mutates self, g Count) returns Count
		self.taken = try self.taken + g otherwise panic("out of range")
		return self.taken
	end 'note'
end 'Taker'

function next(b Box, step Count) returns Slot
	return Slot.held(Box.create(try b.n + step otherwise panic("out of range")))
end 'next'

function main() returns ExitCode
	let v = Box.create(1)
	let s = spawn Taker.create()
	let k = 4 as Count
	var got = 0 as Count
	match next(v, step: k) 'm'
		empty then break
		held(x) then got = try (try await s.note(k) otherwise 0) + x.n otherwise panic("out of range")
	end 'm'
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: an-element-read-subjects-index-is-reassigned-in-a-binding-arm -->
`match try xs.get(i) otherwise …` holds `xs` and not the index `i`, so the `held` arm reassigns `i` (ruling 50 point 4).
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	empty
	held(b Box)
end 'Slot'

typealias Slots = Array with Slot

function main() returns ExitCode
	var xs = Slots.create(0)
	xs.push(Slot.held(Box.create(2)))
	var i = 0 as ElementIndex
	match xs.get(i) 'm'
		empty then break
		held then i = i + 1
	end 'm'
	print("{i}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-copy-of-the-matched-array-is-sent-in-the-next-arm -->
`w = a` moves the array `a` that the `match` over `a.get(0)` reads, and the next arm sends it. The element is `held`, so the program sends one element and prints 1.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

typealias Slots = Array with Slot

service Taker has stopPolicy Drain
	var taken as Count

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function takeAll(mutates self, a Slots) returns Count
		self.taken = try self.taken + (a.count() as Count) otherwise panic("out of range")
		return self.taken
	end 'takeAll'
end 'Taker'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.held(Token.create(2)))
	let s = spawn Taker.create()
	var w = Slots.create(0)
	var got = 0 as Count
	match a.get(0) 'm'
		held then w = a and fallthrough
		empty then got = try await s.takeAll(w) otherwise 0
	end 'm'
	print("{got}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-closure-over-the-matched-variable-cannot-return-what-a-borrowing-call-answers -->
`f` captures `u` and answers `idSlot(u)`, a place borrowed from `u`, so the closure cannot return it as a value of its own.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Keeper has stopPolicy Drain
	var u as Slot

	static function create(consumes x Slot) returns Self
		return Self{u: x}
	end 'create'

	export function peek() returns Count
		return 0
	end 'peek'
end 'Keeper'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let u = Slot.held(Token.create(1))
	var k = spawn Keeper.create(Slot.empty)
	var f = function() gives Slot.empty
	let got = 0 as Count
	match u 'm'
		empty then f = function() gives idSlot(u) and fallthrough
		held then k = spawn Keeper.create(f())
	end 'm'
	print("{got}{try await k.peek() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:39:35: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```

<!-- test: a-closure-over-the-matched-variable-cannot-return-what-a-borrowing-call-answers-as-a-reply -->
The arm that binds nothing returns `apply(function() gives idSlot(u))`, a closure over the matched variable `u` whose result is what `idSlot` borrows from `u`. The closure cannot return a place it borrows, so the reply is refused where the closure returns it (E3900).
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

service Vault has stopPolicy Drain
	var served as Count

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function give(mutates self) returns Slot
		let u = Slot.held(Token.create(1))
		match u 'm'
			empty then return Slot.empty
			held then return apply(function() gives idSlot(u))
		end 'm'
	end 'give'
end 'Vault'

typealias Make = function() returns Slot

function apply(f Make) returns Slot
	return f()
end 'apply'

function idSlot(x Slot) returns borrowed Slot
	return x
end 'idSlot'

function main() returns ExitCode
	let v = spawn Vault.create()
	let got = try await v.give() otherwise Slot.empty
	let n = match got 'g'
		empty gives 0
		held(t) gives t.n
	end 'g'
	print("{n}\n")
	v.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:44: 'idSlot' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 't' of its case 'held'; 'Token' is declared 'is noncopyable'), so declare 'idSlot' 'returns T' to give a value
```
