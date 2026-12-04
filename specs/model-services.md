---
feature: model-services
status: experimental
keywords: [model, capmodel, region, capability]
category: semantics
---

# Services and messages

## Documentation

These cases are programs of the capmodel executable model, translated to Maxon by
`scripts/model-specs/generate.py` (`docs/SPECS.md`, "Model-derived specs") and pinned to the model's verdict on
spawned services, messages and replies. A program the model accepts runs and exits 0; one it refuses fails to compile, with the diagnostic
the compiler gives. A case is written only where the compiler and the model agree, so the suite fails
the day the compiler stops agreeing with a verdict the model pinned. The rule set is `core-m3w-fa25`.

## Tests

<!-- test: model-finding-z-scc-three-cycle-wait-deep -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `scc-three-cycle-wait-deep` of redteamZ/p8.txt, in capmodel `reggio/REPORTRTZ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw
	var n as Num
	var r as Sv.handle

	static function create(n Num, r Sv.handle) returns Self
		return Self{n: n, r: r.clone()}
	end 'create'

	export function m()
		self.n = a(self.r, nV: 1)
	end 'm'
end 'Sw'

function a(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return b(rV, nV: 0)
	end 'i1' else 'e2'
		return 1
	end 'e2'
end 'a'

function b(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return c(rV, nV: 0)
	end 'i1' else 'e2'
		return 2
	end 'e2'
end 'b'

function c(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return a(rV, nV: 0)
	end 'i1' else 'e2'
		return try await rV.ask() otherwise panic("send failed")
	end 'e2'
end 'c'

function main() returns ExitCode
	let rV = spawn Sv.create(0)
	let s = spawn Sw.create(0, r: rV.handle)
	try s.m() otherwise ignore
	s.handle.shutdown()
	s.wait()
	rV.handle.shutdown()
	rV.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:24:18: the message 'm' may wait (it calls 'a', which calls 'b', which calls 'c', which awaits a reply from 'Sv' at line 49) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: model-finding-z-scc-three-cycle-wait-deep-reordered -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `scc-three-cycle-wait-deep-reordered` of redteamZ/p8.txt, in capmodel `reggio/REPORTRTZ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw
	var n as Num
	var r as Sv.handle

	static function create(n Num, r Sv.handle) returns Self
		return Self{n: n, r: r.clone()}
	end 'create'

	export function m()
		self.n = a(self.r, nV: 1)
	end 'm'
end 'Sw'

function c(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return a(rV, nV: 0)
	end 'i1' else 'e2'
		return try await rV.ask() otherwise panic("send failed")
	end 'e2'
end 'c'

function a(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return b(rV, nV: 0)
	end 'i1' else 'e2'
		return 1
	end 'e2'
end 'a'

function b(rV Sv.handle, nV Num) returns Num
	if nV != 0 'i1'
		return c(rV, nV: 0)
	end 'i1' else 'e2'
		return 2
	end 'e2'
end 'b'

function main() returns ExitCode
	let rV = spawn Sv.create(0)
	let s = spawn Sw.create(0, r: rV.handle)
	try s.m() otherwise ignore
	s.handle.shutdown()
	s.wait()
	rV.handle.shutdown()
	rV.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:24:18: the message 'm' may wait (it calls 'a', which calls 'b', which calls 'c', which awaits a reply from 'Sv' at line 33) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: model-finding-z-scc-record-methods -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `scc-record-methods` of redteamZ/p8.txt, in capmodel `reggio/REPORTRTZ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Ka
	var z as Num

	static function create(z Num) returns Self
		return Self{z: z}
	end 'create'

	function m(rV Sv.handle, nV Num) returns Num
		if nV != 0 'i1'
			let k = Kb.create(0)
			return k.m(rV, nV: 0)
		end 'i1' else 'e2'
			return 1
		end 'e2'
	end 'm'
end 'Ka'

type Kb
	var z as Num

	static function create(z Num) returns Self
		return Self{z: z}
	end 'create'

	function m(rV Sv.handle, nV Num) returns Num
		if nV != 0 'i1'
			let k = Ka.create(0)
			return k.m(rV, nV: 0)
		end 'i1' else 'e2'
			return try await rV.ask() otherwise panic("send failed")
		end 'e2'
	end 'm'
end 'Kb'

service Sv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw
	var n as Num
	var r as Sv.handle

	static function create(n Num, r Sv.handle) returns Self
		return Self{n: n, r: r.clone()}
	end 'create'

	export function m()
		let k = Ka.create(0)
		self.n = k.m(self.r, nV: 1)
	end 'm'
end 'Sw'

function main() returns ExitCode
	let rV = spawn Sv.create(0)
	let s = spawn Sw.create(0, r: rV.handle)
	try s.m() otherwise ignore
	s.handle.shutdown()
	s.wait()
	rV.handle.shutdown()
	rV.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:58:18: the message 'm' may wait (it calls 'm', which calls 'm', which awaits a reply from 'Sv' at line 33) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: model-finding-aa-send-fresh-tk -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `send-fresh-tk` of redteamAA/p10.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Rc
	var t as Tk

	static function create(consumes t Tk) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Rc'

function g(r Rc.handle) returns Num
	try r.put(Tk.create(1)) otherwise ignore
	return 0
end 'g'

function main() returns ExitCode
	let r = spawn Rc.create(Tk.create(0))
	_ = g(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-aa-send-local-tk -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `send-local-tk` of redteamAA/p10.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Rc
	var t as Tk

	static function create(consumes t Tk) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Rc'

function g(r Rc.handle) returns Num
	let tV = Tk.create(1)
	try r.put(tV) otherwise ignore
	return 0
end 'g'

function main() returns ExitCode
	let r = spawn Rc.create(Tk.create(0))
	_ = g(r)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-aa-send-iso-slot-then-write -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R3-SEND`; the compiler refuses it with E3217. Model program `send-iso-slot-then-write` of redteamAA/p3.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bt
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bt'

type Hh
	var i as Bt

	static function create(consumes i Bt) returns Self
		return Self{i: i}
	end 'create'
end 'Hh'

service Rcv
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(bV Bt)
		self.n = 1
	end 'take'
end 'Rcv'

function main() returns ExitCode
	let h = Hh.create(Bt.create(1))
	let r = spawn Rcv.create(0)
	try r.take(h.i) otherwise ignore
	h.i.b = 2
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:35:10: parameter `bV` of the message `Rcv.take` is a `Bt` with no capability word, and this `spawn` makes `Rcv` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `take(bV isolated …)` or `take(bV immutable …)`
```

<!-- test: model-finding-aa-spawn-iso-slot-then-write -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R3-SEND`; the compiler refuses it with E3217. Model program `spawn-iso-slot-then-write` of redteamAA/p3.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bt
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bt'

type Hh
	var i as Bt

	static function create(consumes i Bt) returns Self
		return Self{i: i}
	end 'create'
end 'Hh'

service Rcv
	var n as Num

	static function create(bV Bt) returns Self
		return Self{n: 1}
	end 'create'
end 'Rcv'

function main() returns ExitCode
	let h = Hh.create(Bt.create(1))
	_ = spawn Rcv.create(h.i)
	h.i.b = 2
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:31:10: parameter `bV` of the factory `Rcv.create` is a `Bt` with no capability word, and this `spawn` moves its arguments into the state of `Rcv`, a service — whose state is run by whichever green thread takes its next message, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `create(bV isolated …)` or `create(bV immutable …)`
```

<!-- test: model-finding-aa-send-match-payload-unique -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `send-match-payload-unique` of redteamAA/p9.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	have(t Tk)
	none
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Rc
	var t as Tk

	static function create(consumes t Tk) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Rc'

function g(r Rc.handle) returns Num
	let u = UT.have(Tk.create(1))
	match u 'x1'
		have(q) then try r.put(q) otherwise ignore
		none then break
	end 'x1'
	return 0
end 'g'

function main() returns ExitCode
	let r = spawn Rc.create(Tk.create(0))
	_ = g(r)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:32:26: cannot hand 'q' to argument `tV` of the message `Rc.put`: it keeps a unique value, and 'q' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-finding-aa-send-byref-param -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `send-byref-param` of redteamAA/p9.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Rc
	var t as Tk

	static function create(consumes t Tk) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Rc'

function g(r Rc.handle, mutates tV Tk) returns Num
	try r.put(tV) otherwise ignore
	return 0
end 'g'

function main() returns ExitCode
	var tV = Tk.create(1)
	let r = spawn Rc.create(Tk.create(0))
	_ = g(r, tV: tV)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:25:12: cannot hand 'tV' to argument `tV` of the message `Rc.put`: it keeps a unique value, and 'tV' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-finding-aa-send-record-field-unique -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `send-record-field-unique` of redteamAA/p9.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hold
	var tk as Tk

	static function create(tk Tk) returns Self
		return Self{tk: tk}
	end 'create'
end 'Hold'

service Rc
	var t as Tk

	static function create(consumes t Tk) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Rc'

function g(r Rc.handle) returns Num
	let h = Hold.create(Tk.create(1))
	try r.put(h.tk) otherwise ignore
	return 0
end 'g'

function main() returns ExitCode
	let r = spawn Rc.create(Tk.create(0))
	_ = g(r)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:34:12: cannot hand 'h.tk' to argument `tV` of the message `Rc.put`: it keeps a unique value, and a unique value cannot be moved out of a field or an element it was only read from; move it out with `pop` or `remove`, or `swap` it out of an isolated field
```

<!-- test: model-finding-ad-swap-field-self-state -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-ISOREAD`; the compiler refuses it with E3198. Model program `swap-field-self-state` of redteamAD/t3.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service S
	var k as Num
	var b as Box

	static function create(k Num, consumes b Box) returns Self
		return Self{k: k, b: b}
	end 'create'

	export function go()
		_ = exchange(self.b, value: self.b)
	end 'go'
end 'S'

function main() returns ExitCode
	let s = spawn S.create(0, b: Box.create(1))
	try s.go() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3198: <fragment>:21:28: 'self.b' is isolated and cannot be read outside a block; open it with `modify`, or take it out with `swap`
```

<!-- test: model-finding-ae-frozen-field-iso-recv-call-waits -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `frozen-field-iso-recv-call-waits` of redteamAE/p19.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function touch(s S.handle) returns Num
		return waitIt(s)
	end 'touch'
end 'Bx'

type Hd
	var item as Bx

	static function create(consumes item Bx) returns Self
		return Self{item: item}
	end 'create'
end 'Hd'

service S
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'
end 'S'

function waitIt(s S.handle) returns Num
	let r = try s.plain() otherwise panic("send failed")
	return await r
end 'waitIt'

function main() returns ExitCode
	let sv = spawn S.create(0)
	let h = Hd.create(Bx.create(1)) as Hd
	let fh = freeze(h)
	_ = fh.item.touch(sv)
	sv.handle.shutdown()
	sv.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-hx-handle-in-mailbox -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hx-handle-in-mailbox` of redteamAC.hand_ac12, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sf
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(me Sf.handle)
		try me.again(me.clone()) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped then break
			end 'x2'
		end 'h1'
	end 'go'

	export function again(mutates self, me Sf.handle)
		self.n = 1
	end 'again'
end 'Sf'

function main() returns ExitCode
	let s = spawn Sf.create(0)
	try s.go(s.handle) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-send-iso-via-fn -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-send-iso-via-fn` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

service Hr2
	var n as Num
	var t as Tok

	static function create(n Num, consumes t Tok) returns Self
		return Self{n: n, t: t}
	end 'create'

	export function take(mutates self, consumes x Tok)
		self.t = x
	end 'take'
end 'Hr2'

function give(h Hr2.handle, consumes tV Tok)
	try h.take(tV) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
end 'give'

function main() returns ExitCode
	let h = spawn Hr2.create(0, t: Tok.create(0))
	let tV = Tok.create(1) as Tok
	give(h, tV: tV)
	give(h, tV: tV)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:14: use of moved value 'tV': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ad-k-behaviour-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-behaviour-param` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

service Kq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(t Tok)
		keepLocal(t)
		keepLocal(t)
	end 'go'
end 'Kq'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let k = spawn Kq.create(0)
	try k.go(Tok.create(0)) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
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

<!-- test: model-hand-ad-hc-three-chain -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hc-three-chain` of redteamAD.hand_ad5, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias B_handleArray = Array with B.handle

typealias C_handleArray = Array with C.handle

service A
	var k as Num
	var xs as B_handleArray

	static function create(k Num, consumes xs B_handleArray) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{k: k, xs: merge xs}
	end 'create'
end 'A'

service B
	var k as Num
	var xs as C_handleArray

	static function create(k Num, consumes xs C_handleArray) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{k: k, xs: merge xs}
	end 'create'
end 'B'

service C
	var k as Num
	var n as Num

	static function create(k Num, n Num) returns Self
		return Self{k: k, n: n}
	end 'create'
end 'C'

function main() returns ExitCode
	_ = spawn C.create(0, n: 1)
	_ = spawn B.create(0, xs: C_handleArray.create(0))
	_ = spawn A.create(0, xs: B_handleArray.create(0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-hc-spawn-in-factory-cycle -->
<!-- skip: language difference: a service has one owner, which the scope that holds it ends, and the conversion writes the end only where a local holds the owner: here a holder keeps it, a field of an owned value, an element or a service's state, or what its handle was handed on to (README, Where it differs from Maxon: Services) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `hc-spawn-in-factory-cycle` of redteamAD.hand_ad5, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service B
	var k as Num

	static function create(x Num) returns Self
		return Self{k: x}
	end 'create'
end 'B'

service A
	var k as Num
	var b as B.handle

	static function create(x Num) returns Self
		let b2 = spawn B.create(x)
		return Self{k: x, b: b2.handle}
	end 'create'
end 'A'

function main() returns ExitCode
	_ = spawn A.create(0)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-d-spawn-in-factory-chain -->
<!-- skip: language difference: a service has one owner, which the scope that holds it ends, and the conversion writes the end only where a local holds the owner: here a holder keeps it, a field of an owned value, an element or a service's state, or what its handle was handed on to (README, Where it differs from Maxon: Services) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `d-spawn-in-factory-chain` of redteamAD.hand_ad8, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Pl
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function mth() returns Num
		return self.n
	end 'mth'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Pl'

service Qq
	var n as Num

	static function create(p Pl.handle) returns Self
		return Self{n: 1}
	end 'create'
end 'Qq'

service Rr
	var n as Num
	var q as Qq.handle

	static function create(p Pl.handle) returns Self
		let qq = spawn Qq.create(p.clone())
		return Self{q: qq.handle, n: 2}
	end 'create'
end 'Rr'

function main() returns ExitCode
	let p = spawn Pl.create(0)
	_ = spawn Rr.create(p.handle)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ae-f-plain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-plain` of redteamAE.hand_ae3, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Q
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function ping() returns Num
		return 5
	end 'ping'

	export function poke(mutates self)
		self.k = 1
	end 'poke'
end 'Q'

service Fw
	var n as Num

	static function create(o Q.handle) returns Self
		return Self{n: 1}
	end 'create'
end 'Fw'

function main() returns ExitCode
	let q = spawn Q.create(0)
	let fw = spawn Fw.create(q.handle)
	fw.handle.shutdown()
	fw.wait()
	q.handle.shutdown()
	q.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ae-h-msg-await -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `h-msg-await` of redteamAE.hand_ae3, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Q
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function ping() returns Num
		return 5
	end 'ping'

	export function poke(mutates self)
		self.k = 1
	end 'poke'
end 'Q'

service Mw
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(o Q.handle) returns Num
		let r = try o.ping() otherwise panic("send failed")
		_ = await r
		return 0
	end 'go'
end 'Mw'

function main() returns ExitCode
	let q = spawn Q.create(0)
	let m = spawn Mw.create(0)
	let r = try m.go(q.handle) otherwise panic("send failed")
	_ = await r
	m.handle.shutdown()
	m.wait()
	q.handle.shutdown()
	q.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:27:18: the message 'go' may wait (it awaits a reply from 'Q' at line 29) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: model-hand-af-p3-holder-await-payload-direct -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `p3-holder-await-payload-direct` of redteamAF.hand_af11, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service S2
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'
end 'S2'

service D
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(s S2.handle)
		let q = try s.plain() otherwise panic("send failed")
		_ = await q
	end 'go'
end 'D'

function main() returns ExitCode
	let s = spawn S2.create(0)
	let d = spawn D.create(0)
	try d.go(s.handle) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:23:18: the message 'go' may wait (it awaits a reply from 'S2' at line 25) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: model-hand-af-h5-owned-payload-carries-handle -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-WRITE`; the compiler refuses it with E3197. Model program `h5-owned-payload-carries-handle` of redteamAF.hand_af7, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Hu
	none
	has(h Hx)
end 'Hu'

type Hx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Hx'

service Fx
	var n as Num
	var h as Hx

	static function create(n Num, consumes h Hx) returns Self
		return Self{n: n, h: h}
	end 'create'

	export function put(me Fx.handle)
		let u = Hu.has(Hx.create(1))
		match u 'x1'
			none then break
			has(q) then self.h = q
		end 'x1'
	end 'put'
end 'Fx'

function main() returns ExitCode
	let f = spawn Fx.create(0, h: Hx.create(0))
	try f.put(f.handle) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:30:16: cannot write 'h' through 'self', which is read-only while 'x1' is open
```

<!-- test: model-hand-ag-u1-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let uV = UT.have(Tk.create(1))
	_ = Holdu.create(UT.none)
	_ = UTArray.create(0)
	match uV 'x1'
		none then break
		have then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u2-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u2-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function f(uV UT, su Su.handle, hd Holdu, ua UTArray)
	match uV 'x1'
		none then break
		have then break
	end 'x1'
end 'f'

function main() returns ExitCode
	let su = spawn Su.create(0)
	let hd = Holdu.create(UT.none)
	let ua = UTArray.create(0)
	f(UT.have(Tk.create(1)), su: su, hd: hd, ua: ua)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u3-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u3-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let hd = Holdu.create(UT.have(Tk.create(1)))
	_ = UTArray.create(0)
	match hd.u 'x1'
		none then break
		have then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u1-copy -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u1-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let uV = UT.have(Tk.create(1))
	_ = Holdu.create(UT.none)
	_ = UTArray.create(0)
	match uV 'x1'
		none then break
		have then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u2-copy -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u2-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function f(uV UT, su Su.handle, hd Holdu, ua UTArray)
	match uV 'x1'
		none then break
		have then break
	end 'x1'
end 'f'

function main() returns ExitCode
	let su = spawn Su.create(0)
	let hd = Holdu.create(UT.none)
	let ua = UTArray.create(0)
	f(UT.have(Tk.create(1)), su: su, hd: hd, ua: ua)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u3-copy -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `u3-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let hd = Holdu.create(UT.have(Tk.create(1)))
	_ = UTArray.create(0)
	match hd.u 'x1'
		none then break
		have then let ignored1 = hd.u
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:88:17: cannot bind '_' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ag-u1-call -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u1-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function eatUT(uV UT)
	match uV 'x1'
		none then break
		have(tV) then tV.n = 2
	end 'x1'
end 'eatUT'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let uV = UT.have(Tk.create(1))
	_ = Holdu.create(UT.none)
	_ = UTArray.create(0)
	match uV 'x1'
		none then break
		have then eatUT(uV)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u2-call -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u2-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function eatUT(uV UT)
	match uV 'x1'
		none then break
		have(tV) then tV.n = 2
	end 'x1'
end 'eatUT'

function f(uV UT, su Su.handle, hd Holdu, ua UTArray)
	match uV 'x1'
		none then break
		have then eatUT(uV)
	end 'x1'
end 'f'

function main() returns ExitCode
	let su = spawn Su.create(0)
	let hd = Holdu.create(UT.none)
	let ua = UTArray.create(0)
	f(UT.have(Tk.create(1)), su: su, hd: hd, ua: ua)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u3-call -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u3-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

type Holdu
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Holdu'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(uV UT)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes uV UI)
		match uV 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(uV UJ)
		match uV 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function eatUT(uV UT)
	match uV 'x1'
		none then break
		have(tV) then tV.n = 2
	end 'x1'
end 'eatUT'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let hd = Holdu.create(UT.have(Tk.create(1)))
	_ = UTArray.create(0)
	match hd.u 'x1'
		none then break
		have then eatUT(hd.u)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-j1-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `j1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(u UT)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes u UI)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(u UJ)
		match u 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let u = UJ.have(Tj.create(1, t: Tk.create(2)))
	match u 'x1'
		none then break
		have then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-j1-inner-read -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `j1-inner-read` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(u UT)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes u UI)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(u UJ)
		match u 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let u = UJ.have(Tj.create(1, t: Tk.create(2)))
	match u 'x1'
		none then break
		have(j) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-j1-inner-write -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `j1-inner-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(u UT)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes u UI)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(u UJ)
		match u 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let u = UJ.have(Tj.create(1, t: Tk.create(2)))
	match u 'x1'
		none then break
		have(j) then j.t.n = 5
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-j1-inner-move -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `j1-inner-move` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

union UI
	none
	have(t Tk)
end 'UI'

union UJ
	none
	have(j Tj)
end 'UJ'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tj is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tj'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(u UT)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'take'

	export function takeI(consumes u UI)
		match u 'x1'
			none then break
			have(tV) then tV.n = 1
		end 'x1'
	end 'takeI'

	export function takeJ(u UJ)
		match u 'x1'
			none then break
			have(j) then j.n = 1
		end 'x1'
	end 'takeJ'

	export function takeK(tV Tk)
		tV.n = 3
	end 'takeK'

	export function plain() returns Num
		return 1
	end 'plain'
end 'Su'

function main() returns ExitCode
	_ = spawn Su.create(0)
	let u = UJ.have(Tj.create(1, t: Tk.create(2)))
	match u 'x1'
		none then break
		have(j) then let ignored1 = j.t
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:78:20: cannot bind '_' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ag-f1-none -->
<!-- skip: language difference: what crosses into a service is moved or frozen, never lent (README, Where it differs from Maxon: Services) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for _ in xs 'f1'
		let ignored1 = 0 as Num
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-f2-none -->
<!-- skip: language difference: what crosses into a service is moved or frozen, never lent (README, Where it differs from Maxon: Services) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f2-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for _ in h.xs 'f1'
		let ignored1 = 0 as Num
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-f1-copy -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f1-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for _ in xs 'f1'
		let ignored1 = xs
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:11: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f2-copy -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `f2-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for _ in h.xs 'f1'
		let ignored1 = h.xs
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:7: cannot bind '_' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ag-f1-copy-read -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f1-copy-read` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		let ignored1 = xs
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:11: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f2-copy-read -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `f2-copy-read` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for t in h.xs 'f1'
		let ignored1 = h.xs
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:7: cannot bind '_' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ag-f1-copy-write -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `f1-copy-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		let ignored1 = xs
		t.n = 4
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:11: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f2-copy-write -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `f2-copy-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for t in h.xs 'f1'
		let ignored1 = h.xs
		t.n = 4
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:7: cannot bind '_' to a unique value read out of a field or an element: the field or element goes on owning it, and a unique value has one name; read what is needed through the field without binding it, or move it out with `pop` or `remove`
```

<!-- test: model-hand-ag-f1-call -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R4-ARG`; the compiler refuses it with E3207. Model program `f1-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function eatArr(xs TkArray)
	for x in xs 'f1'
		x.n = 2
	end 'f1'
end 'eatArr'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for _ in xs 'f1'
		eatArr(xs)
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3207: <fragment>:38:10: 'eatArr' needs a writable parameter 'xs' at line 29; 'xs' is read-only while 'f1' is open
```

<!-- test: model-hand-ag-f2-call -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R4-ARG`; the compiler refuses it with E3207. Model program `f2-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function eatArr(xsV TkArray)
	for x in xsV 'f1'
		x.n = 2
	end 'f1'
end 'eatArr'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for _ in h.xs 'f1'
		eatArr(h.xs)
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3207: <fragment>:46:10: 'eatArr' needs a writable parameter 'xsV' at line 37; 'h' is read-only while 'f1' is open
```

<!-- test: model-hand-ag-f1-call-write -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R4-ARG`; the compiler refuses it with E3207. Model program `f1-call-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function eatArr(xs TkArray)
	for x in xs 'f1'
		x.n = 2
	end 'f1'
end 'eatArr'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		eatArr(xs)
		t.n = 4
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3207: <fragment>:38:10: 'eatArr' needs a writable parameter 'xs' at line 29; 'xs' is read-only while 'f1' is open
```

<!-- test: model-hand-ag-f2-call-write -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R4-ARG`; the compiler refuses it with E3207. Model program `f2-call-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function eatArr(xsV TkArray)
	for x in xsV 'f1'
		x.n = 2
	end 'f1'
end 'eatArr'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for t in h.xs 'f1'
		eatArr(h.xs)
		t.n = 4
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3207: <fragment>:46:10: 'eatArr' needs a writable parameter 'xsV' at line 37; 'h' is read-only while 'f1' is open
```

<!-- test: model-hand-ag-f1-send -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `f1-send` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	let su = spawn Sa.create(0)
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		try su.takeA(xs) otherwise (sendFailure) 'h2'
			match sendFailure 'x3'
				serviceStopped then break
			end 'x3'
		end 'h2'
		t.n = 5
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:16: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f2-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `f2-send` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	let su = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for t in h.xs 'f1'
		try su.takeA(h.xs) otherwise (sendFailure) 'h2'
			match sendFailure 'x3'
				serviceStopped then break
			end 'x3'
		end 'h2'
		t.n = 5
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:16: cannot hand 'h.xs' to argument `xsV` of the message `Sa.takeA`: it keeps a unique value, and a unique value cannot be moved out of a field or an element it was only read from; move it out with `pop` or `remove`, or `swap` it out of an isolated field
```

<!-- test: model-hand-ag-f1-assign -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-SLOT`; the compiler refuses it with E3203. Model program `f1-assign` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xs TkArray)
		for x in xs 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	var xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		xs = TkArray.create(0)
		t.n = 6
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3203: <fragment>:32:3: 'xs' roots what 'f1' lends or iterates and cannot be reassigned or passed by reference inside it
```

<!-- test: model-hand-ag-f2-assign -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-WRITE`; the compiler refuses it with E3197. Model program `f2-assign` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Hs2'

service Sa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(xsV TkArray)
		for x in xsV 'f1'
			x.n = 1
		end 'f1'
	end 'takeA'
end 'Sa'

function main() returns ExitCode
	_ = spawn Sa.create(0)
	let h = Hs2.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for t in h.xs 'f1'
		h.xs = TkArray.create(0)
		t.n = 6
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:40:3: cannot write 'xs' through 'h', which is read-only while 'f1' drains it
```

<!-- test: model-hand-ah-i3-fresh-into-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-fresh-into-send` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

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

function main() returns ExitCode
	let w = Bx.create(1)
	let k = spawn Sk.create(0)
	try k.take(w) otherwise ignore
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-local-let-then-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-local-let-then-send` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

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

function main() returns ExitCode
	var w = Bx.create(1)
	w.n = 4
	let k = spawn Sk.create(0)
	try k.take(w) otherwise ignore
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-plain-try-full-mailbox-handle-in-handler -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `plain-try-full-mailbox-handle-in-handler` of redteamAH.hand_ah9, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sc
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function poke(mutates self)
		self.n = 1
	end 'poke'
end 'Sc'

service Cap1
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeH(mutates self, h Sc.handle)
		self.n = 1
	end 'takeH'

	export function busy()
		var i = 1 as Num
		var j = 1 as Num
		while i != 0 'w1'
			i = j
			j = lg(0)
		end 'w1'
	end 'busy'

	export function poke(mutates self)
		self.n = 1
	end 'poke'
end 'Cap1'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let k = spawn Cap1.create(0)
	let s = spawn Sc.create(0)
	try k.busy() otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	try k.poke() otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped then break
		end 'x4'
	end 'h3'
	try k.takeH(s.handle) otherwise (sendFailure) 'h5'
		match sendFailure 'x6'
			serviceStopped then try s.poke() otherwise ignore
		end 'x6'
	end 'h5'
	s.handle.shutdown()
	s.wait()
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a7-lend-result-sent -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `a7-lend-result-sent` of redteamAI.hand_ai1, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function idUT(x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take(idUT(u)) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:39:24: 'idUT(u)' crosses to the service it is sent to only as the whole of its region, and it may still name 'u', which the `match` 'x1' holds across its arms; hand it over before or after the `match`
```

<!-- test: model-hand-ai-c6-send-payload -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c6-send-payload` of redteamAI.hand_ai1, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sw
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function putU(x UT)
	end 'putU'
	export function putT(x Tk)
	end 'putT'
end 'Sw'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sw.create(0)
	match u 'x1'
		none then break
		have(t) then try s.putT(t) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:39:27: cannot hand 't' to argument `x` of the message `Sw.putT`: it keeps a unique value, and 't' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-ai-c7-spawn-payload -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c7-spawn-payload` of redteamAI.hand_ai1, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sq
	var t as Tk

	static function create(x Tk) returns Self
		return Self{t: x}
	end 'create'
end 'Sq'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	match u 'x1'
		none then break
		have(tV) then _ = spawn Sq.create(tV)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:29:41: cannot hand 'tV' to argument `x` of `spawn Sq.create(…)`: it keeps a unique value, and 'tV' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-ai-p-none-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1 then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-none-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1 then break
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-none-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-none-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1 then break
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fb
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fb
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fb
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-fr-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-fr-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fr.keep
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-fr-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-fr-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fr.keep
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-keepin-fr-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-keepin-fr-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = fr.keep
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then break
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then break
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-fr-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-fr-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then fr.keep = o.keep
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-fr-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-fr-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then fr.keep = o.keep
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-out-fr-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-out-fr-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then fr.keep = o.keep
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-newin-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-newin-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = Bx.create(5)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-newin-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-newin-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = Bx.create(5)
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-newin-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-newin-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep = Bx.create(5)
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-fieldint-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-fieldint-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep.n = 6
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-fieldint-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-fieldint-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep.n = 6
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-fieldint-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-fieldint-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
	match u 'x1'
		q0 then break
		q1(o) then o.keep.n = 6
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-i-none-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1 then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-i-none-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1 then break
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-i-none-none-fr -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-none-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1 then break
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-i-swap-item-fb-none-none -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `i-swap-item-fb-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1(o) then _ = exchange(o.item, value: fb)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:64:39: 'fb' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated Bx`, or pass a copy
```

<!-- test: model-hand-ai-i-swap-item-fb-none-fb -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `i-swap-item-fb-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1(o) then _ = exchange(o.item, value: fb)
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:64:39: 'fb' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated Bx`, or pass a copy
```

<!-- test: model-hand-ai-i-swap-item-fb-none-fr -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `i-swap-item-fb-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Iq
	i0
	i1(w Wo)
end 'Iq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	let fr = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let u = Iq.i1(Wo.create(Bx.create(0), item: Bx.create(1))) as Iq
	match u 'x1'
		i0 then break
		i1(o) then _ = exchange(o.item, value: fb)
	end 'x1'
	fr.keep.n = 4
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:64:39: 'fb' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted. Declare it `as isolated Bx`, or pass a copy
```

<!-- test: model-hand-ai-a-none-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1 then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a-none-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1 then break
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a-push-fb-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-push-fb-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1(o) then o.push(fb)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a-push-fb-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-push-fb-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1(o) then o.push(fb)
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a-push-new-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-push-new-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1(o) then o.push(Bx.create(1))
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-a-push-new-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-push-new-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Aq
	a0
	a1(xs BxArray)
end 'Aq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Aq.a1(BxArray.create(0)) as Aq
	match u 'x1'
		a0 then break
		a1(o) then o.push(Bx.create(1))
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-ia-none-none-none -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ia-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Ia
	j0
	j1(xs BxArray)
end 'Ia'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Ia.j1(BxArray.create(0)) as Ia
	match u 'x1'
		j0 then break
		j1 then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-ia-none-none-fb -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ia-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

union Ia
	j0
	j1(xs BxArray)
end 'Ia'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function main() returns ExitCode
	let fb = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	_ = BxArray.create(0)
	let u = Ia.j1(BxArray.create(0)) as Ia
	match u 'x1'
		j0 then break
		j1 then break
	end 'x1'
	fb.n = 2
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-loop-carry-out -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p-loop-carry-out` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

union Pq
	q0
	q1(w Wo)
end 'Pq'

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

service Sv3
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function takeW(consumes w Wo)
	end 'takeW'
	export function takeA(consumes a BxArray)
	end 'takeA'

	export function eatPq(consumes u Pq)
		match u 'x1'
			q0 then break
			q1(o) then o.keep.n = 3
		end 'x1'
	end 'eatPq'
end 'Sv3'

function lg(x Num) returns Num
	return x
end 'lg'

function takeWo(consumes w Wo)
end 'takeWo'

function main() returns ExitCode
	_ = Bx.create(7)
	_ = Wo.create(Bx.create(8), item: Bx.create(9))
	_ = spawn Sv3.create(0)
	let keepc = Bx.create(1)
	var i = 2 as Num
	while i != 0 'w1'
		let u = Pq.q1(Wo.create(Bx.create(0), item: Bx.create(1))) as Pq
		match u 'x2'
			q0 then break
			q1(o) then takeWo(o)
		end 'x2'
		keepc.n = 3
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-send-closure -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `send-closure` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

service Sw
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
	export function putU(x UT)
	end 'putU'
	export function putT(x Tk)
	end 'putT'
end 'Sw'

function f(consumes t Tk, h Kp)
	let u = t
	let s = spawn Sw.create(0)
	try s.putU(UT.have(u)) otherwise ignore
	s.handle.shutdown()
	s.wait()
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:53:10: use of moved value 't': its ownership moved to the parameter 't' of 'f', which keeps it
```

<!-- test: model-hand-aj-spawn-rename-2 -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `spawn-rename` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

service Sk4
	var k as Tk

	static function create(x Tk) returns Self
		return Self{k: x}
	end 'create'
end 'Sk4'

function f(t Tk, h Kp)
	let u = t
	_ = spawn Sk4.create(u)
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:31:27: cannot hand 'u' to argument `x` of `spawn Sk4.create(…)`: it keeps a unique value, and 'u' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-aj-ipm-factory-iso-store -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ipm-factory-iso-store` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sf2
	var b as Bx
	var n as Num

	static function create(consumes bV Bx) returns Self
		return Self{b: bV, n: 1}
	end 'create'
end 'Sf2'

function main() returns ExitCode
	_ = spawn Sf2.create(Bx.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:17:18: cannot store an isolated 'Bx' into 'Sf2.b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-aj-ipm-factory-iso-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ipm-factory-iso-merge` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sf2
	var b as Bx
	var n as Num

	static function create(consumes bV Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge bV, n: 1}
	end 'create'
end 'Sf2'

function main() returns ExitCode
	_ = spawn Sf2.create(Bx.create(1))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-ipm-msg-plain-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ipm-msg-plain-store` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sm2
	var t as Tk
	var n as Num

	static function create(consumes t Tk, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{t: merge t, n: n}
	end 'create'

	export function put(tV Tk)
		self.t = tV
	end 'put'
end 'Sm2'

function main() returns ExitCode
	let s = spawn Sm2.create(Tk.create(0), n: 0)
	try s.put(Tk.create(1)) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-ipm-msg-iso-rename-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ipm-msg-iso-rename-store` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm3
	var b as Bx
	var n as Num

	static function create(consumes b Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b, n: n}
	end 'create'

	export function put(consumes bV Bx)
		let c = bV
		self.b = c
	end 'put'
end 'Sm3'

function main() returns ExitCode
	let s = spawn Sm3.create(Bx.create(0), n: 0)
	try s.put(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:22:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-aj-ipm-msg-iso-union-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `ipm-msg-iso-union-store` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Pc
	u0
	u1(b Bx)
end 'Pc'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm4
	var u as Pc
	var n as Num

	static function create(consumes u Pc, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, n: n}
	end 'create'

	export function put(consumes b Bx)
		self.u = Pc.u1(b)
	end 'put'
end 'Sm4'

function main() returns ExitCode
	let s = spawn Sm4.create(Pc.u0, n: 0)
	try s.put(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:26:18: cannot store an isolated 'Bx' into 'Pc.u1.b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-aj-ipm-msg-iso-match-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ipm-msg-iso-match-store` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Pc
	u0
	u1(b Bx)
end 'Pc'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Sm5
	var b as Bx
	var n as Num

	static function create(consumes b Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b, n: n}
	end 'create'

	export function put(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(bV) then self.b = bV
		end 'x1'
	end 'put'
end 'Sm5'

function main() returns ExitCode
	let s = spawn Sm5.create(Bx.create(0), n: 0)
	try s.put(Pc.u1(Bx.create(1))) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-al-u-unique-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `u-unique-result` of redteamAL/hand_al1.txt, in capmodel `reggio/REPORTRTAL.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Stq
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeT(t Tq)
		t.b.n = 9
	end 'takeT'
end 'Stq'

function wrap(t Tq) returns Tq
	return Tq.create(2, b: t.b)
end 'wrap'

function main() returns ExitCode
	let s = spawn Stq.create(0)
	let q = Tq.create(1, b: Bx.create(2))
	let r = wrap(q)
	try s.takeT(r) otherwise ignore
	q.b.n = 3
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:58:14: 'r' crosses to the service it is sent to only as the whole of its region, and 'Tq' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-al-u-union-result -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `u-union-result` of redteamAL/hand_al1.txt, in capmodel `reggio/REPORTRTAL.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Su
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeU(x UQ)
		match x 'x1'
			none then break
			have(t) then t.b.n = 9
		end 'x1'
	end 'takeU'
end 'Su'

function wrapU(t Tq) returns UQ
	return UQ.have(Tq.create(2, b: t.b))
end 'wrapU'

function main() returns ExitCode
	let s = spawn Su.create(0)
	let q = Tq.create(1, b: Bx.create(2))
	let r = wrapU(q)
	try s.takeU(r) otherwise ignore
	q.b.n = 3
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:66:14: 'r' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-an-c3-unique-move-h-send-nb -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c3-unique-move-h-send-nb` of redteamAN.hand_an2, in capmodel `reggio/REPORTRTAN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var u as UT
	var n as Num

	static function create(u UT, n Num) returns Self
		return Self{u: u, n: n}
	end 'create'
end 'Ht'

service Sy4
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(x Ht)
		match x.u 'x1'
			none then break
			have(t) then t.n = 7
		end 'x1'
	end 'take'
end 'Sy4'

function main() returns ExitCode
	let h = Ht.create(UT.have(Tk.create(1)), n: 0)
	let g = Ht.create(UT.none, n: 0)
	let s = spawn Sy4.create(0)
	match (h if 1 != 0 else g).u 'x1'
		none then break
		have then try s.take(h) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:47:24: cannot hand 'h' to the service it is sent to: 'h' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-an-p1-swap-state-plain-payload -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p1-swap-state-plain-payload` of redteamAN.hand_an3, in capmodel `reggio/REPORTRTAN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UP
	none
	have(t Pb)
end 'UP'

type Pb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Pb'

service Ks2
	var u as UP
	var pk as Pb

	static function create(consumes u UP, consumes pk Pb) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: u, pk: merge pk}
	end 'create'

	export function go()
		match exchange(self.u, value: UP.none 'x1')
			none then break
			have(t) then self.pk = t
		end 'x1'
	end 'go'

	export function peek()
		self.pk.n = 1
	end 'peek'
end 'Ks2'

function mkUP() returns UP
	return UP.have(Pb.create(1))
end 'mkUP'

function main() returns ExitCode
	let s = spawn Ks2.create(mkUP(), pk: Pb.create(0))
	try s.go() otherwise ignore
	try s.peek() otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-a1-param-idcall-send -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-param-idcall-send` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function fwdSend(consumes x UT)
	let y = idUT(x)
	let s = spawn Sy.create(0)
	try s.take(y) otherwise ignore
	s.handle.shutdown()
	s.wait()
end 'fwdSend'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	fwdSend(u)
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:17: use of moved value 'u': its ownership moved to the parameter 'x' of 'fwdSend', which keeps it
```

<!-- test: model-hand-ap-a1-param-idcall-send-tk -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-param-idcall-send-tk` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sv3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function tk(t Tk)
	end 'tk'
end 'Sv3'

function eatTk(x Tk)
end 'eatTk'

function idTk(consumes x Tk) returns Tk
	return x
end 'idTk'

function fwdSendTk(consumes x Tk)
	let y = idTk(x)
	let s = spawn Sv3.create(0)
	try s.tk(y) otherwise ignore
	s.handle.shutdown()
	s.wait()
end 'fwdSendTk'

function main() returns ExitCode
	let t = Tk.create(1)
	fwdSendTk(t)
	eatTk(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:8: use of moved value 't': its ownership moved to the parameter 'x' of 'fwdSendTk', which keeps it
```

<!-- test: model-hand-ap-a1-param-rename-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-param-rename-send` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function readHd(x Hd)
end 'readHd'

function fwdSendD(x Hd)
	let y = x
	let s = spawn Sh3.create(0)
	try s.takeH(y) otherwise ignore
end 'fwdSendD'

function main() returns ExitCode
	let h = Hd.create(UT.none)
	fwdSendD(h)
	readHd(h)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:46:14: cannot hand 'y' to argument `x` of the message `Sh3.takeH`: it keeps a unique value, and 'y' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-ap-a1-forbind-idcall -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-forbind-idcall` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sv3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function tk(t Tk)
	end 'tk'
end 'Sv3'

function eatTk(x Tk)
end 'eatTk'

function idTk(x Tk) returns Tk
	return x
end 'idTk'

function main() returns ExitCode
	let a = TkArray.create(0)
	a.push(Tk.create(1))
	let s = spawn Sv3.create(0)
	for e in a 'f1'
		let y = idTk(e)
		try s.tk(y) otherwise ignore
	end 'f1'
	for e in a 'f2'
		eatTk(e)
	end 'f2'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:38:11: cannot pass 'e' to parameter 'x' of 'idTk': it keeps a unique value, and 'e' is only lent by the loop; move it out with `pop` or `remove`
```

<!-- test: model-hand-ap-a1-forbind-direct -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-forbind-direct` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sv3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function tk(t Tk)
	end 'tk'
end 'Sv3'

function main() returns ExitCode
	let a = TkArray.create(0)
	a.push(Tk.create(1))
	let s = spawn Sv3.create(0)
	for e in a 'f1'
		try s.tk(e) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:30:12: cannot hand 'e' to argument `t` of the message `Sv3.tk`: it keeps a unique value, and 'e' is only lent by the loop; move it out with `pop` or `remove`
```

<!-- test: model-hand-ap-a1-pick-send -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a1-pick-send` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function pickUT(consumes x UT, consumes y UT) returns UT
	return (x if lg(1) != 0 else y)
end 'pickUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	let c = pickUT(u, y: v)
	try s.take(c) otherwise ignore
	_ = peekUT(u)
	_ = peekUT(v)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:51:17: use of moved value 'u': its ownership moved to the parameter 'x' of 'pickUT', which keeps it
error E3102: <fragment>:52:17: use of moved value 'v': its ownership moved to the parameter 'y' of 'pickUT', which keeps it
```

<!-- test: model-hand-ap-g1-generic-arr-plain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `g1-generic-arr-plain` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BxArray = Array with Bx

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type ArB is noncopyable
	var xs as BxArray

	static function create(xs BxArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'ArB'

service SArB
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x ArB)
	end 'take'
end 'SArB'

function peekArB(x ArB)
end 'peekArB'

function main() returns ExitCode
	let a = BxArray.create(0)
	let g = ArB.create(a)
	peekArB(g)
	peekArB(g)
	let s = spawn SArB.create(0)
	try s.take(g) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:45:13: 'g' crosses to the service it is sent to only as the whole of its region, and 'ArB' is not closed: 'ArB.xs' is a plain 'BxArray' that other code may still name. Declare 'xs' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-closed-arr -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `g1-closed-arr` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ar is noncopyable
	var xs as TkArray

	static function create(consumes xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Ar'

service SAr
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x Ar)
	end 'take'
end 'SAr'

function peekAr(x Ar)
end 'peekAr'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let g = Ar.create(a)
	peekAr(g)
	peekAr(g)
	let s = spawn SAr.create(0)
	try s.take(g) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-g1-closed-arr-local-kept -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `g1-closed-arr-local-kept` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ar is noncopyable
	var xs as TkArray

	static function create(consumes xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Ar'

service SAr
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x Ar)
	end 'take'
end 'SAr'

function peekAr(x Ar)
end 'peekAr'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let g = Ar.create(a)
	peekAr(g)
	let s = spawn SAr.create(0)
	try s.take(g) otherwise ignore
	a.push(Tk.create(2))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:2: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ap-g1-recursive-plain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200, E4014. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `g1-recursive-plain` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union NUB
	nil
	cons(c NdB)
end 'NUB'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type NdB is noncopyable
	var next as NUB
	var b as Bx

	static function create(next NUB, b Bx) returns Self
		return Self{next: next, b: b}
	end 'create'
end 'NdB'

service SNdB
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x NdB)
	end 'take'
end 'SNdB'

function peekNdB(x NdB)
end 'peekNdB'

function main() returns ExitCode
	let l = NdB.create(NUB.nil, b: Bx.create(1))
	peekNdB(l)
	peekNdB(l)
	let s = spawn SNdB.create(0)
	try s.take(l) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:7: type 'NUB' contains a reference cycle (via NUB → cons.c: NdB → next: NUB); recursive type references are not allowed
error E3200: <fragment>:49:13: 'l' crosses to the service it is sent to only as the whole of its region, and 'NdB' is not closed: 'NdB.next' is a plain 'NUB' that other code may still name. Declare 'next' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-recursive-plain-deep -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200, E4014. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `g1-recursive-plain-deep` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union NUB
	nil
	cons(c NdB)
end 'NUB'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type NdB is noncopyable
	var next as NUB
	var b as Bx

	static function create(next NUB, b Bx) returns Self
		return Self{next: next, b: b}
	end 'create'
end 'NdB'

service SNdB
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x NdB)
	end 'take'
end 'SNdB'

function peekNdB(x NdB)
end 'peekNdB'

function main() returns ExitCode
	let l = NdB.create(NUB.cons(NdB.create(NUB.nil, b: Bx.create(2))), b: Bx.create(1))
	peekNdB(l)
	peekNdB(l)
	let s = spawn SNdB.create(0)
	try s.take(l) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:7: type 'NUB' contains a reference cycle (via NUB → cons.c: NdB → next: NUB); recursive type references are not allowed
error E3200: <fragment>:49:13: 'l' crosses to the service it is sent to only as the whole of its region, and 'NdB' is not closed: 'NdB.next' is a plain 'NUB' that other code may still name. Declare 'next' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-union-plain-case -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `g1-union-plain-case` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UM
	a0(t Tk)
	a1(b Bx)
end 'UM'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SUM
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UM)
	end 'take'
end 'SUM'

function peekUM(x UM)
end 'peekUM'

function main() returns ExitCode
	let u = UM.a1(Bx.create(1))
	peekUM(u)
	peekUM(u)
	let s = spawn SUM.create(0)
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:48:13: 'u' crosses to the service it is sent to only as the whole of its region, and 'UM' is not closed: 'UM.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-union-plain-case-kept -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `g1-union-plain-case-kept` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UM
	a0(t Tk)
	a1(b Bx)
end 'UM'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SUM
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UM)
	end 'take'
end 'SUM'

function peekUM(x UM)
end 'peekUM'

function main() returns ExitCode
	let b = Bx.create(1)
	let u = UM.a1(b)
	peekUM(u)
	peekUM(u)
	let s = spawn SUM.create(0)
	try s.take(u) otherwise ignore
	b.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:49:13: 'u' crosses to the service it is sent to only as the whole of its region, and 'UM' is not closed: 'UM.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-g1-union-closed-iso-case -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `g1-union-closed-iso-case` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQi
	a0(t Tk)
	a1(b Bx)
end 'UQi'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SQi
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UQi)
	end 'take'
end 'SQi'

function peekQi(x UQi)
end 'peekQi'

function main() returns ExitCode
	let u = UQi.a1(Bx.create(1))
	peekQi(u)
	peekQi(u)
	let s = spawn SQi.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-g1-int-array-plain -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `g1-int-array-plain` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Ia is noncopyable
	var xs as NumArray

	static function create(xs NumArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Ia'

service SIa
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x Ia)
	end 'take'
end 'SIa'

function peekIa(x Ia)
end 'peekIa'

function main() returns ExitCode
	let h = Ia.create(NumArray.create(0))
	peekIa(h)
	peekIa(h)
	let s = spawn SIa.create(0)
	try s.take(h) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:36:13: 'h' crosses to the service it is sent to only as the whole of its region, and 'Ia' is not closed: 'Ia.xs' is a plain 'NumArray' that other code may still name. Declare 'xs' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-ap-h7-before-alias -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `h7-before-alias` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	let c = idUT(u)
	match u 'x1'
		none then break
		have then try s.take(c) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:8: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-ap-h7-before-alias-v -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `h7-before-alias-v` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function pickUT(consumes x UT, consumes y UT) returns UT
	return (x if lg(1) != 0 else y)
end 'pickUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	let c = pickUT(u, y: v)
	match v 'x1'
		none then break
		have then try s.take(c) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:43:8: use of moved value 'v': its ownership moved to the parameter 'y' of 'pickUT', which keeps it
```

<!-- test: model-hand-ap-h8-cond-subject-other -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h8-cond-subject-other` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	match (u if lg(1) != 0 else v) 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-ap-h8-cond-in-arm -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h8-cond-in-arm` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take((v if lg(1) != 0 else u)) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:24: cannot hand '(v if lg(1) != 0 else u)' to the service it is sent to: '(v if lg(1) != 0 else u)' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-ap-h8-cond-in-arm-first -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h8-cond-in-arm-first` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take((u if lg(1) != 0 else v)) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:24: cannot hand '(u if lg(1) != 0 else v)' to the service it is sent to: '(u if lg(1) != 0 else v)' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-ap-h14-for-lend-root -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h14-for-lend-root` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SaT
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x TkArray)
	end 'take'
end 'SaT'

function main() returns ExitCode
	let a = TkArray.create(0)
	a.push(Tk.create(1))
	let t = spawn SaT.create(0)
	for _ in a 'f1'
		try t.take(a) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:14: use of moved value 'a': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-lend-other -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `h14-for-lend-other` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let s = spawn Sy.create(0)
	for _ in a 'f1'
		try s.take(u) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:14: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-lend-other-bound -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h14-for-lend-other-bound` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function main() returns ExitCode
	_ = UT.have(Tk.create(1))
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let t = spawn Sh3.create(0)
	for _ in a 'f1'
		let h = Hd.create(UT.none)
		try t.takeH(h) otherwise ignore
	end 'f1'
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-h14-for-lend-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h14-for-lend-after` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SaT
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x TkArray)
	end 'take'
end 'SaT'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let t = spawn SaT.create(0)
	for e in a 'f1'
		let ignored1 = e.n
	end 'f1'
	try t.take(a) otherwise ignore
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-h14-for-two-arrays -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `h14-for-two-arrays` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SaT
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x TkArray)
	end 'take'
end 'SaT'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let b = TkArray.create(0)
	let t = spawn SaT.create(0)
	for _ in a 'f1'
		try t.take(b) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:14: use of moved value 'b': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-over-cond -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h14-for-over-cond` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SaT
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x TkArray)
	end 'take'
end 'SaT'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	var b = TkArray.create(0)
	b.push(Tk.create(2))
	let t = spawn SaT.create(0)
	for _ in (a if lg(1) != 0 else b) 'f1'
		try t.take(b) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:14: use of moved value 'b': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-in-holder -->
<!-- skip: language difference: a loop holds the collection it walks (README, Where it differs from Maxon: `for` loops) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `h14-for-in-holder` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ta is noncopyable
	var arr as TkArray

	static function create(arr TkArray) returns Self
		return Self{arr: arr}
	end 'create'
end 'Ta'

service SAr2
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x Ta)
	end 'take'
end 'SAr2'

function main() returns ExitCode
	let h = Ta.create(TkArray.create(0))
	h.arr.push(Tk.create(1))
	let t = spawn SAr2.create(0)
	for _ in h.arr 'f1'
		try t.take(h) otherwise ignore
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:14: use of moved value 'h': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-w1-for-window-decl-inside -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w1-for-window-decl-inside` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	var a = TkArray.create(0)
	a.push(Tk.create(1))
	let s = spawn Sy.create(0)
	for _ in a 'f1'
		let u = UT.have(Tk.create(1))
		try s.take(u) otherwise ignore
	end 'f1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-w1-while-outer -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `w1-while-outer` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 1 as Num
	while kV != 0 'w1'
		try s.take(u) otherwise ignore
		kV = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:14: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-w1-while-refill-var -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w1-while-refill-var` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		try s.take(u) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-w1-behaviour-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w1-behaviour-param` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Bp
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes x UT)
		let s = spawn Sy.create(0)
		try s.take(x) otherwise ignore
		s.shutdown()
	end 'go'
end 'Bp'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let b = spawn Bp.create(0)
	try b.go(u) otherwise ignore
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-w1-behaviour-param-idcall -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w1-behaviour-param-idcall` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Bp
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes x UT)
		let s = spawn Sy.create(0)
		let y = idUT(x)
		try s.take(y) otherwise ignore
		s.shutdown()
	end 'go'
end 'Bp'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let b = spawn Bp.create(0)
	try b.go(u) otherwise ignore
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-w1-method-self -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `R18-UNIQUE`; the compiler refuses it with E3214. Model program `w1-method-self` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hs2 is noncopyable
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'

	function go()
		let s = spawn Sy.create(0)
		let y = idUT(self.u)
		try s.take(y) otherwise ignore
	end 'go'
end 'Hs2'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function idUT(x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let h = Hs2.create(UT.have(Tk.create(1)))
	h.go()
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:26:11: cannot pass 'self.u' to parameter 'x' of 'idUT': it keeps a unique value, and a unique value cannot be moved out of a field or an element it was only read from; move it out with `pop` or `remove`, or `swap` it out of an isolated field
```

<!-- test: model-hand-ap-w1-rec-fn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `w1-rec-fn` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function rec(kV Num)
	let u = UT.have(Tk.create(1))
	if kV != 0 'i1'
		rec(lg(0))
	end 'i1'
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
end 'rec'

function main() returns ExitCode
	rec(2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-subject-same -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `m1-cond-subject-same` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match (u if lg(1) != 0 else u) 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:39:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-ap-m1-cond-same-keep-ok -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-cond-same-keep-ok` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function lg(x Num) returns Num
	return x
end 'lg'

function stash(consumes x UT, mutates h Hd)
	h.u = x
end 'stash'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var h = Hd.create(UT.none)
	stash((uV if lg(1) != 0 else uV), h: h)
	let t = spawn Sh3.create(0)
	try t.takeH(h) otherwise ignore
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-lend-leaf -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m1-cond-lend-leaf` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	let c = (u if lg(1) != 0 else idUT(u))
	try s.take(c) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ap-m1-cond-lend-both -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m1-cond-lend-both` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	let c = (idUT(u) if lg(1) != 0 else idUT(u))
	try s.take(c) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:17: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-ap-m1-cond-pick-same -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-cond-pick-same` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	let c = (u if lg(1) != 0 else u)
	let d = (c if lg(1) != 0 else c)
	try s.take(d) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-stash-ret-same-holder -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-cond-stash-ret-same-holder` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function stashRet(consumes x UT, mutates h Hd) returns UT
	h.u = x
	return UT.none
end 'stashRet'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var h = Hd.create(UT.none)
	let s = spawn Sy.create(0)
	let c = (stashRet(uV, h: h) if lg(0) != 0 else stashRet(uV, h: h))
	try s.take(c) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-stash-two-holders -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-cond-stash-two-holders` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function lg(x Num) returns Num
	return x
end 'lg'

function stashRet(consumes x UT, mutates h Hd) returns UT
	h.u = x
	return UT.none
end 'stashRet'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var h = Hd.create(UT.none)
	var g = Hd.create(UT.none)
	let t = spawn Sh3.create(0)
	_ = (stashRet(uV, h: h) if lg(0) != 0 else stashRet(uV, h: g))
	try t.takeH(h) otherwise ignore
	try t.takeH(g) otherwise ignore
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-stash-two-holders-b -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m1-cond-stash-two-holders-b` of redteamAP.hand_ap4, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function stashRet(consumes x UT, mutates h Hd) returns UT
	h.u = x
	return UT.none
end 'stashRet'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var h = Hd.create(UT.none)
	var g = Hd.create(UT.none)
	let t = spawn Sh3.create(0)
	let c = (stashRet(uV, h: h) if lg(1) != 0 else stashRet(uV, h: g))
	_ = peekUT(c)
	try t.takeH(h) otherwise ignore
	try t.takeH(g) otherwise ignore
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-k1-cond-two-args-same-sent -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k1-cond-two-args-same-sent` of redteamAP.hand_ap5, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function lg(x Num) returns Num
	return x
end 'lg'

function keep2(x UT, y UT, h Hd, g Hd)
	h.u = x
	g.u = y
end 'keep2'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	let h = Hd.create(UT.none)
	let g = Hd.create(UT.none)
	let t = spawn Sh3.create(0)
	keep2((uV if lg(1) != 0 else uV), y: (uV if lg(0) != 0 else uV), h: h, g: g)
	try t.takeH(h) otherwise ignore
	try t.takeH(g) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:52:62: 'uV' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ap-k1-cond-arm-keeps-lend-other -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k1-cond-arm-keeps-lend-other` of redteamAP.hand_ap5, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function lg(x Num) returns Num
	return x
end 'lg'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function keepRet(consumes x UT, mutates h Hd) returns UT
	h.u = x
	return UT.none
end 'keepRet'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var h = Hd.create(UT.none)
	let t = spawn Sh3.create(0)
	let s = spawn Sy.create(0)
	let c = (keepRet(uV, h: h) if lg(0) != 0 else idUT(uV))
	try t.takeH(h) otherwise ignore
	try s.take(c) otherwise ignore
	s.handle.shutdown()
	s.wait()
	t.handle.shutdown()
	t.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-m6-cond-same-var-both-arms-sent -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m6-cond-same-var-both-arms-sent` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-m7-cond-arm-moves-and-reads -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m7-cond-arm-moves-and-reads` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	let q = (idUT(u) if lg(1) != 0 else u)
	try s.take(q) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ar-m8-cond-in-loop-moved-once -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m8-cond-in-loop-moved-once` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		let q = (u if lg(1) != 0 else u)
		try s.take(q) otherwise ignore
		kV = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:12: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ar-m9-cond-nested-same -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m9-cond-nested-same` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take(((u if lg(0) != 0 else u) if lg(1) != 0 else u)) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-m10-cond-arm-twice-in-arm -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (README, Where it differs from Maxon: No two names reach one place in a call) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m10-cond-arm-twice-in-arm` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function two(x UT, y UT) returns UT
	return x
end 'two'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take((two(u, y: u) if lg(1) != 0 else UT.none)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:24: 'u' is passed at two arguments of this call, and a unique value has one name; pass it once
```

<!-- test: model-hand-ar-m11-cond-read-then-arm -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m11-cond-read-then-arm` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take((u if lg(peekUT(idUT(u))) != 0 else UT.none)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:48:14: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-ar-l1-cond-loop-once -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l1-cond-loop-once` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		try s.take((u if lg(1) != 0 else u)) otherwise ignore
		kV = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:15: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ar-l2-cond-loop-refill -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `l2-cond-loop-refill` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		try s.take((u if lg(1) != 0 else u)) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-l3-cond-loop-conditional-refill -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l3-cond-loop-conditional-refill` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		try s.take((u if lg(1) != 0 else u)) otherwise ignore
		if lg(kV) != 0 'i2'
			u = UT.have(Tk.create(2))
		end 'i2'
		kV = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:15: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ar-l4-cond-two-vars-one-arm -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l4-cond-two-vars-one-arm` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let w = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	try s.take((u if lg(1) != 0 else w)) otherwise ignore
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:13: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ar-l5-cond-var-then-field-read -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `l5-cond-var-then-field-read` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:45:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-ar-i5-iso-payload-bind-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-LEND`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `i5-iso-payload-bind-send` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UIq
	qnone
	qhave(t Tk)
end 'UIq'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hq is noncopyable
	var u as UIq

	static function create(u UIq) returns Self
		return Self{u: u}
	end 'create'
end 'Hq'

service St
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function tk(t Tk)
	end 'tk'
end 'St'

function main() returns ExitCode
	let t = spawn St.create(0)
	let h = Hq.create(UIq.qhave(Tk.create(1)))
	match h.u 'x1'
		qnone then break
		qhave(p) then try t.tk(p) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:42:26: cannot hand 'p' to argument `t` of the message `St.tk`: it keeps a unique value, and 'p' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-fa14-m-isolated-bx-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-isolated-bx-store` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes bV Bx)
		self.b = bV
	end 'put'
end 'Zm'

function main() returns ExitCode
	let r = spawn Zm.create(Bx.create(0))
	let bV = Bx.create(1) as Bx
	try r.put(bV) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:20:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-m-factory-param-store -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-factory-param-store` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm3
	var b as Bx

	static function create(consumes bV Bx) returns Self
		return Self{b: bV}
	end 'create'
end 'Zm3'

function main() returns ExitCode
	_ = spawn Zm3.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:16:18: cannot store an isolated 'Bx' into 'Zm3.b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-m-store-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-store-twice` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm2
	var b as Bx
	var c as Bx

	static function create(consumes b Bx, consumes c Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b, c: merge c}
	end 'create'

	export function put(consumes bV Bx)
		self.b = bV
		self.c = bV
	end 'put'
end 'Zm2'

function main() returns ExitCode
	let r = spawn Zm2.create(Bx.create(0), c: Bx.create(0))
	let bV = Bx.create(1) as Bx
	try r.put(bV) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:21:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-m-store-then-read -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-store-then-read` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm5
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes bV Bx)
		self.b = bV
		takeBx(bV)
	end 'put'
end 'Zm5'

function takeBx(consumes bV Bx)
end 'takeBx'

function main() returns ExitCode
	_ = spawn Zm5.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:20:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-m-lent-payload -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-lent-payload` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm6
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(bV) then self.b = bV
		end 'x1'
	end 'put'
end 'Zm6'

function main() returns ExitCode
	_ = spawn Zm6.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:27:25: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-m-store-into-local-record -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `m-store-into-local-record` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Zp
	var b as Bx

	static function create(b Bx) returns Self
		return Self{b: b}
	end 'create'
end 'Zp'

service Zm7
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function put(consumes bV Bx)
		let h = Zp.create(Bx.create(0))
		h.b = bV
	end 'put'
end 'Zm7'

function main() returns ExitCode
	_ = spawn Zm7.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:29:9: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-l-nonlinear-param-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `l-nonlinear-param-send` of redteamFA14.hand_fa14b, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zb
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function take(consumes b Bx)
		takeBx(b)
	end 'take'
end 'Zb'

function takeBx(consumes b Bx)
end 'takeBx'

function sendB(b Bx, a Zb.handle)
	try a.take(b) otherwise ignore
end 'sendB'

function main() returns ExitCode
	let a = spawn Zb.create(0)
	sendB(Bx.create(1), a: a)
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:29:13: 'b' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa14-a-mp-store-then-modify -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `a-mp-store-then-modify` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zc
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes bV Bx)
		self.b = bV
		self.b.n = 3
	end 'put'
end 'Zc'

function main() returns ExitCode
	_ = spawn Zc.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:20:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-a-mp-store-in-loop -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `a-mp-store-in-loop` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zc
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes bV Bx)
		var i = 2 as Num
		while i != 0 'w1'
			self.b = bV
			i = lg(0)
		end 'w1'
	end 'put'
end 'Zc'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Zc.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:22:13: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa14-a-mp-store-sent-on -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `a-mp-store-sent-on` of redteamFA14.hand_fa14d, in capmodel `reggio/REPORTFA14.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Zm
	var b as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{b: merge b}
	end 'create'

	export function put(consumes bV Bx)
		self.b = bV
	end 'put'
end 'Zm'

function main() returns ExitCode
	_ = spawn Zm.create(Bx.create(0))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:20:12: cannot store an isolated 'Bx' into 'b', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa15-d8-message-param -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `d8-message-param` of redteamFA15.hand_fa15a, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kz
	var n as Num
	var b as Bx

	static function create(n Num, consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, b: merge b}
	end 'create'

	export function take(consumes bV Bx)
		takeB(bV)
	end 'take'

	export function eat(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then takeB(o)
		end 'x1'
	end 'eat'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then x.n = 1
			q1(y) then takeB(y)
		end 'x1'
	end 'eatMq'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(bV) then self.b = bV
		end 'x1'
	end 'eatPc'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kz'

function takeB(consumes bV Bx)
end 'takeB'

function main() returns ExitCode
	let k = spawn Kz.create(0, b: Bx.create(0))
	try k.eat(Ub.u1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-e10-message-twice -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `e10-message-twice` of redteamFA15.hand_fa15a, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kt
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function eatTwice(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then takeB(o)
		end 'x1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'eatTwice'
end 'Kt'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	let k = spawn Kt.create(0)
	try k.eatTwice(Ub.u1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:9: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-e12-send-after -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `e12-send-after` of redteamFA15.hand_fa15a, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kz
	var n as Num
	var b as Bx

	static function create(n Num, consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, b: merge b}
	end 'create'

	export function take(consumes bV Bx)
		takeB(bV)
	end 'take'

	export function eat(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then takeB(o)
		end 'x1'
	end 'eat'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then x.n = 1
			q1(y) then takeB(y)
		end 'x1'
	end 'eatMq'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(bV) then self.b = bV
		end 'x1'
	end 'eatPc'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kz'

function takeB(consumes bV Bx)
end 'takeB'

function main() returns ExitCode
	let k = spawn Kz.create(0, b: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
	try k.eat(u) otherwise (sendFailure) 'h2'
		match sendFailure 'x3'
			serviceStopped then break
		end 'x3'
	end 'h2'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:76:12: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-let-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-ub-let-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:76:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-let-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-ub-let-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:81:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-let-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Ub.u1(Bx.create(5)) as Ub
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-loopfresh-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-loopfresh-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Ub.u1(Bx.create(5)) as Ub
		match w 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-loopfresh-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-loopfresh-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Ub.u1(Bx.create(5)) as Ub
		match w 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-let-loopfresh-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-ub-let-loopfresh-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Ub.u1(Bx.create(5)) as Ub
		match w 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:82:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-let-loopfresh-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-let-loopfresh-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Ub.u1(Bx.create(5)) as Ub
		match w 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-ub-param-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:75:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-param-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ub-param-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-ub-param-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:80:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-ub-param-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ub-param-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Ub)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Ub.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then takeB(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-mq-let-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then takeTwo(o, b: o)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:76:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-mq-let-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then o.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then break
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeB(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-mq-let-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:81:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-mq-let-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Mq.q1(Bx.create(5)) as Mq
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then o.n = 3
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-loopfresh-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-loopfresh-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Mq.q1(Bx.create(5)) as Mq
		match w 'x2'
			q0(xa) then xa.n = 1
			q1(o) then break
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-loopfresh-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-loopfresh-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Mq.q1(Bx.create(5)) as Mq
		match w 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeB(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-let-loopfresh-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-mq-let-loopfresh-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Mq.q1(Bx.create(5)) as Mq
		match w 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeTwo(o, b: o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:82:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-mq-let-loopfresh-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-let-loopfresh-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Mq.q1(Bx.create(5)) as Mq
		match w 'x2'
			q0(xa) then xa.n = 1
			q1(o) then o.n = 3
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then break
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then takeB(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-mq-param-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then takeTwo(o, b: o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:75:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-mq-param-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		q0(xa) then xa.n = 1
		q1(o) then o.n = 3
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then break
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeB(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-mq-param-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-mq-param-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:80:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-mq-param-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-mq-param-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Mq)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			q0(xa) then xa.n = 1
			q1(o) then o.n = 3
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Mq.q1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-top-readfn -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-top-readfn` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function readB(b Bx)
end 'readB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	match u 'x1'
		u0 then break
		u1(o) then readB(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `m-pc-let-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:76:22: 'o' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa15-m-pc-let-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-iffy-readfn -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-iffy-readfn` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function readB(b Bx)
end 'readB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then readB(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `m-pc-let-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Pc.u1(Bx.create(5)) as Pc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:81:23: 'o' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa15-m-pc-let-loopfresh-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-loopfresh-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Pc.u1(Bx.create(5)) as Pc
		match w 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-loopfresh-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-loopfresh-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Pc.u1(Bx.create(5)) as Pc
		match w 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-loopfresh-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-loopfresh-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Pc.u1(Bx.create(5)) as Pc
		match w 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-loopfresh-readfn -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-let-loopfresh-readfn` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function readB(b Bx)
end 'readB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Pc.u1(Bx.create(5)) as Pc
		match w 'x2'
			u0 then break
			u1(o) then readB(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-let-loopfresh-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `m-pc-let-loopfresh-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Pc.u1(Bx.create(5)) as Pc
		match w 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:82:23: 'o' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa15-m-pc-param-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-top-readfn -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-top-readfn` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function readB(b Bx)
end 'readB'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then readB(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `m-pc-param-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:75:22: 'o' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa15-m-pc-param-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-iffy-readfn -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-pc-param-iffy-readfn` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function readB(b Bx)
end 'readB'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then readB(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-pc-param-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `m-pc-param-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Pc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Pc.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:80:23: 'o' is not isolated: only a clean call, a `swap` or an `isolated` local goes where an isolated value is wanted; pass a copy
```

<!-- test: model-hand-fa15-m-ut-let-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	match u 'x1'
		none then break
		have(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	match u 'x1'
		none then break
		have(o) then o.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeT(consumes t Tk)
end 'takeT'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	match u 'x1'
		none then break
		have(o) then takeT(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then break
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then o.n = 3
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeT(consumes t Tk)
end 'takeT'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = UT.have(Tk.create(5)) as UT
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then takeT(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-loopfresh-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-loopfresh-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = UT.have(Tk.create(5)) as UT
		match w 'x2'
			none then break
			have(o) then break
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-loopfresh-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-loopfresh-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = UT.have(Tk.create(5)) as UT
		match w 'x2'
			none then break
			have(o) then o.n = 3
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-let-loopfresh-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-let-loopfresh-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeT(consumes t Tk)
end 'takeT'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = UT.have(Tk.create(5)) as UT
		match w 'x2'
			none then break
			have(o) then takeT(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		none then break
		have(o) then break
	end 'x1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		none then break
		have(o) then o.n = 3
	end 'x1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeT(consumes t Tk)
end 'takeT'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		none then break
		have(o) then takeT(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then break
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then o.n = 3
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-ut-param-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-ut-param-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union UT
	none
	have(t Tk)
end 'UT'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeT(consumes t Tk)
end 'takeT'

function f(consumes u UT)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			none then break
			have(o) then takeT(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(UT.have(Tk.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-vc-let-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:81:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-vc-let-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-vc-let-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:86:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-vc-let-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	let u = Vc.u1(Bx.create(5)) as Vc
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-loopfresh-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-loopfresh-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Vc.u1(Bx.create(5)) as Vc
		match w 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-loopfresh-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-loopfresh-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Vc.u1(Bx.create(5)) as Vc
		match w 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-let-loopfresh-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-vc-let-loopfresh-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Vc.u1(Bx.create(5)) as Vc
		match w 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:87:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-vc-let-loopfresh-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-let-loopfresh-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	var i = 2 as Num
	while i != 0 'w1'
		let w = Vc.u1(Bx.create(5)) as Vc
		match w 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-top-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-top-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then break
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-top-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-top-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeB(o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-top-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-vc-param-top-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then takeTwo(o, b: o)
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:80:25: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-vc-param-top-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-top-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	match u 'x1'
		u0 then break
		u1(o) then o.n = 3
	end 'x1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-iffy-use -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-iffy-use` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then break
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-iffy-take -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-iffy-take` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeB(consumes b Bx)
end 'takeB'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeB(o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-m-vc-param-iffy-twice -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m-vc-param-iffy-twice` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function takeTwo(consumes a Bx, consumes b Bx)
end 'takeTwo'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then takeTwo(o, b: o)
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:85:26: use of moved value 'o': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa15-m-vc-param-iffy-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-vc-param-iffy-write` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Vc
	u0
	u1(b Bx)
end 'Vc'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes u Vc)
	_ = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	if lg(1) != 0 'i1'
		match u 'x2'
			u0 then break
			u1(o) then o.n = 3
		end 'x2'
	end 'i1'
end 'f'

function main() returns ExitCode
	f(Vc.u1(Bx.create(5)))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-b-ub-state -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-ub-state` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	let k = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	try k.eatUb(Ub.u1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-b-pc-state -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-pc-state` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	let k = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	try k.eatPc(Pc.u1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-b-mq-state -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-mq-state` of redteamFA15.hand_fa15b, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

union Pc
	u0
	u1(b Bx)
end 'Pc'

union Mq
	q0(x Bx)
	q1(y Bx)
end 'Mq'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kw
	var n as Num
	var keep as Bx
	var item as Bx

	static function create(n Num, consumes keep Bx, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{n: n, keep: merge keep, item: item}
	end 'create'

	export function putB(consumes b Bx)
		self.item = b
	end 'putB'

	export function eatUb(consumes u Ub)
		match u 'x1'
			u0 then break
			u1(o) then self.item = o
		end 'x1'
	end 'eatUb'

	export function eatPc(consumes u Pc)
		match u 'x1'
			u0 then break
			u1(o) then self.keep = o
		end 'x1'
	end 'eatPc'

	export function eatMq(consumes u Mq)
		match u 'x1'
			q0(x) then self.keep = x
			q1(y) then self.item = y
		end 'x1'
	end 'eatMq'

	export function plain() returns Num
		return 5
	end 'plain'
end 'Kw'

function main() returns ExitCode
	let k = spawn Kw.create(0, keep: Bx.create(0), item: Bx.create(0))
	try k.eatMq(Mq.q1(Bx.create(1))) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then break
		end 'x2'
	end 'h1'
	try k.eatMq(Mq.q0(Bx.create(2))) otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped then break
		end 'x4'
	end 'h3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa15-c21-unique-spawn -->
<!-- skip: language difference: the process exits as soon as main returns, as Go's does, cutting off what still runs, where maxon drains its services after main, so a one-shot that main returns without waiting for never runs (README, Where it differs from Maxon: Services) -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c21-unique-spawn` of redteamFA15.hand_fa15c, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var t as Tk

	static function create(x Tk) returns Self
		return Self{t: x}
	end 'create'
end 'Sk'

function main() returns ExitCode
	let u = UT.have(Tk.create(1)) as UT
	match u 'x1'
		none then break
		have(tV) then _ = spawn Sk.create(tV)
	end 'x1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-message -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-message` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sr
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function tk(consumes t Tk)
		var u = t
		u.n = 2
	end 'tk'
end 'Sr'

function main() returns ExitCode
	let s = spawn Sr.create(0)
	try s.tk(Tk.create(1)) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `r-send` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

service Sr
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function tk(t Tk)
		let u = t
		u.n = 2
	end 'tk'
end 'Sr'

function f(t Tk, h Kp)
	let u = t
	let s = spawn Sr.create(0)
	try s.tk(u) otherwise ignore
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:37:11: cannot hand 'u' to argument `t` of the message `Sr.tk`: it keeps a unique value, and 'u' is only borrowed by this code, and only the code that owns a unique value hands it to another green thread; move it in from its owner
```

<!-- test: model-hand-fa17-w-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `w-send` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy3'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy3.create(0)
	match u 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:35:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa17-w-spawn -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `w-spawn` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk3
	var u as UT

	static function create(x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk3'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	match uV 'x1'
		none then break
		have then _ = spawn Sk3.create(uV)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:29:38: cannot hand 'uV' to the service the `spawn` starts: 'uV' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa17-i-msg-store -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `i-msg-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kq
	var keep as Bx
	var kt as Tk
	var item as Bx

	static function create(consumes keep Bx, consumes kt Tk, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, kt: merge kt, item: item}
	end 'create'

	export function put(consumes b Bx)
		self.keep = b
	end 'put'

	export function putM(consumes b Bx)
		// TODO: 'merge' region expressions are not supported in minimaxon
		self.keep = merge b
	end 'putM'

	export function putT(t Tk)
		self.kt = t
	end 'putT'

	export function putI(consumes b Bx)
		self.item = b
	end 'putI'
end 'Kq'

function main() returns ExitCode
	let k = spawn Kq.create(Bx.create(0), kt: Tk.create(0), item: Bx.create(1))
	try k.put(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:30:15: cannot store an isolated 'Bx' into 'keep', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa17-i-msg-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-msg-merge` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kq
	var keep as Bx
	var kt as Tk
	var item as Bx

	static function create(consumes keep Bx, consumes kt Tk, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, kt: merge kt, item: item}
	end 'create'

	export function putM(consumes b Bx)
		// TODO: 'merge' region expressions are not supported in minimaxon
		self.keep = merge b
	end 'putM'

	export function putT(t Tk)
		self.kt = t
	end 'putT'

	export function putI(consumes b Bx)
		self.item = b
	end 'putI'
end 'Kq'

function main() returns ExitCode
	let k = spawn Kq.create(Bx.create(0), kt: Tk.create(0), item: Bx.create(1))
	try k.putM(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-i-msg-unique-noword -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-msg-unique-noword` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kq
	var keep as Bx
	var kt as Tk
	var item as Bx

	static function create(consumes keep Bx, consumes kt Tk, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, kt: merge kt, item: item}
	end 'create'

	export function putM(consumes b Bx)
		// TODO: 'merge' region expressions are not supported in minimaxon
		self.keep = merge b
	end 'putM'

	export function putT(t Tk)
		self.kt = t
	end 'putT'

	export function putI(consumes b Bx)
		self.item = b
	end 'putI'
end 'Kq'

function main() returns ExitCode
	let k = spawn Kq.create(Bx.create(0), kt: Tk.create(0), item: Bx.create(1))
	try k.putT(Tk.create(1)) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-i-msg-iso-slot -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-msg-iso-slot` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Kq
	var keep as Bx
	var kt as Tk
	var item as Bx

	static function create(consumes keep Bx, consumes kt Tk, consumes item Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, kt: merge kt, item: item}
	end 'create'

	export function putM(consumes b Bx)
		// TODO: 'merge' region expressions are not supported in minimaxon
		self.keep = merge b
	end 'putM'

	export function putT(t Tk)
		self.kt = t
	end 'putT'

	export function putI(consumes b Bx)
		self.item = b
	end 'putI'
end 'Kq'

function main() returns ExitCode
	let k = spawn Kq.create(Bx.create(0), kt: Tk.create(0), item: Bx.create(1))
	try k.putI(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-i-factory-store -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `i-factory-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kf
	var keep as Bx

	static function create(consumes b Bx) returns Self
		return Self{keep: b}
	end 'create'
end 'Kf'

function main() returns ExitCode
	_ = spawn Kf.create(Bx.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:16:21: cannot store an isolated 'Bx' into 'Kf.keep', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa17-i-factory-merge -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i-factory-merge` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kf
	var keep as Bx

	static function create(consumes b Bx) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge b}
	end 'create'
end 'Kf'

function main() returns ExitCode
	_ = spawn Kf.create(Bx.create(1))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-i-msg-local -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-STORE`; the compiler refuses it with E3196. Model program `i-msg-local` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kl
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function put(consumes b Bx)
		var x = Bx.create(0)
		x = b
	end 'put'
end 'Kl'

function main() returns ExitCode
	let k = spawn Kl.create(0)
	try k.put(Bx.create(1)) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3196: <fragment>:21:7: cannot store an isolated 'Bx' into 'x', which holds a mutable 'Bx'; `merge` it first
```

<!-- test: model-hand-fa19-arm-local-holder-to-writer -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `arm-local-holder-to-writer` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrQ(x UQ)
	match x 'x1'
		none then break
		have(z) then z.n = 0
	end 'x1'
end 'wrQ'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	match u 'x1'
		none then break
		have then wrQ(u)
	end 'x1'
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-arm-param-holder-to-writer -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `arm-param-holder-to-writer` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrQ(x UQ)
	match x 'x1'
		none then break
		have(z) then z.n = 0
	end 'x1'
end 'wrQ'

function f(u UQ, o Ko, s Sac.handle)
	match u 'x1'
		none then break
		have then wrQ(u)
	end 'x1'
end 'f'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	f(u, o: o, s: s)
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-arm-field-holder-to-writer -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `arm-field-holder-to-writer` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

type Hq is noncopyable
	var u as UQ
	var xs as TqArray
	var n as Num

	static function create(u UQ, xs TqArray, n Num) returns Self
		return Self{u: u, xs: xs, n: n}
	end 'create'
end 'Hq'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrQ(x UQ)
	match x 'x1'
		none then break
		have(z) then z.n = 0
	end 'x1'
end 'wrQ'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let h = Hq.create(UQ.have(Tq.create(1, b: Bx.create(2))), xs: TqArray.create(0), n: 0)
	match h.u 'x1'
		none then break
		have then wrQ(h.u)
	end 'x1'
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-arm-state-holder-to-writer -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `arm-state-holder-to-writer` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	export function go(s Sac.handle) returns Num
		let o = Ko.create(Bx.create(0), n: 0)
		match self.u 'x1'
			none then break
			have then wrQ(self.u)
		end 'x1'
		o.n = 1
		return 1
	end 'go'
end 'Sv'

function wrQ(x UQ)
	match x 'x1'
		none then break
		have(z) then z.n = 0
	end 'x1'
end 'wrQ'

function main() returns ExitCode
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go(s.handle) otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-local-outer-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-local-outer-write` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for t in xs 'f1'
		o.n = 5
		t.n = 2
	end 'f1'
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-local-outer-call -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-local-outer-call` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrK(k Ko)
	k.n = 5
end 'wrK'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for t in xs 'f1'
		wrK(o)
		t.n = 2
	end 'f1'
	wrK(o)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-local-plain-part-stored -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-local-plain-part-stored` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for t in xs 'f1'
		o.keep = t.b
		t.b.n = 3
	end 'f1'
	o.keep.n = 7
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-param-outer-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-param-outer-write` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function f(xs TqArray, o Ko, s Sac.handle)
	for t in xs 'f1'
		o.n = 5
		t.n = 2
	end 'f1'
end 'f'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	f(xs, o: o, s: s)
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-param-outer-call -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-param-outer-call` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrK(k Ko)
	k.n = 5
end 'wrK'

function f(xs TqArray, o Ko, s Sac.handle)
	for t in xs 'f1'
		wrK(o)
		t.n = 2
	end 'f1'
end 'f'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	f(xs, o: o, s: s)
	wrK(o)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-param-plain-part-stored -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-param-plain-part-stored` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function f(xs TqArray, o Ko, s Sac.handle)
	for t in xs 'f1'
		o.keep = t.b
		t.b.n = 3
	end 'f1'
end 'f'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	f(xs, o: o, s: s)
	o.keep.n = 7
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-field-outer-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-field-outer-write` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

type Hq is noncopyable
	var u as UQ
	var xs as TqArray
	var n as Num

	static function create(u UQ, xs TqArray, n Num) returns Self
		return Self{u: u, xs: xs, n: n}
	end 'create'
end 'Hq'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let h = Hq.create(UQ.none, xs: TqArray.create(0), n: 0)
	h.xs.push(Tq.create(1, b: Bx.create(2)))
	for t in h.xs 'f1'
		o.n = 5
		t.n = 2
	end 'f1'
	o.n = 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-field-outer-call -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-field-outer-call` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

type Hq is noncopyable
	var u as UQ
	var xs as TqArray
	var n as Num

	static function create(u UQ, xs TqArray, n Num) returns Self
		return Self{u: u, xs: xs, n: n}
	end 'create'
end 'Hq'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function wrK(k Ko)
	k.n = 5
end 'wrK'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let h = Hq.create(UQ.none, xs: TqArray.create(0), n: 0)
	h.xs.push(Tq.create(1, b: Bx.create(2)))
	for t in h.xs 'f1'
		wrK(o)
		t.n = 2
	end 'f1'
	wrK(o)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-field-plain-part-stored -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-field-plain-part-stored` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

type Hq is noncopyable
	var u as UQ
	var xs as TqArray
	var n as Num

	static function create(u UQ, xs TqArray, n Num) returns Self
		return Self{u: u, xs: xs, n: n}
	end 'create'
end 'Hq'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

function main() returns ExitCode
	let o = Ko.create(Bx.create(0), n: 0)
	_ = spawn Sac.create(Bx.create(0), n: 0)
	let h = Hq.create(UQ.none, xs: TqArray.create(0), n: 0)
	h.xs.push(Tq.create(1, b: Bx.create(2)))
	for t in h.xs 'f1'
		o.keep = t.b
		t.b.n = 3
	end 'f1'
	o.keep.n = 7
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-state-outer-write -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-state-outer-write` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

service Sv
	var xs as TqArray
	var k as Num

	static function create(consumes xs TqArray, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{xs: merge xs, k: k}
	end 'create'

	export function add()
		self.xs.push(Tq.create(1, b: Bx.create(2)))
	end 'add'

	export function go(s Sac.handle) returns Num
		let o = Ko.create(Bx.create(0), n: 0)
		for t in self.xs 'f1'
			o.n = 5
			t.n = 2
		end 'f1'
		o.n = 1
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let v = spawn Sv.create(TqArray.create(0), k: 0)
	try v.add() otherwise ignore
	let r = try v.go(s.handle) otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-state-outer-call -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-state-outer-call` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

service Sv
	var xs as TqArray
	var k as Num

	static function create(consumes xs TqArray, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{xs: merge xs, k: k}
	end 'create'

	export function add()
		self.xs.push(Tq.create(1, b: Bx.create(2)))
	end 'add'

	export function go(s Sac.handle) returns Num
		let o = Ko.create(Bx.create(0), n: 0)
		for t in self.xs 'f1'
			wrK(o)
			t.n = 2
		end 'f1'
		wrK(o)
		return 1
	end 'go'
end 'Sv'

function wrK(kV Ko)
	kV.n = 5
end 'wrK'

function main() returns ExitCode
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let v = spawn Sv.create(TqArray.create(0), k: 0)
	try v.add() otherwise ignore
	let r = try v.go(s.handle) otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-for-state-plain-part-stored -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `for-state-plain-part-stored` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sac
	var keep as Bx
	var n as Num

	static function create(consumes keep Bx, n Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{keep: merge keep, n: n}
	end 'create'
end 'Sac'

service Sv
	var xs as TqArray
	var k as Num

	static function create(consumes xs TqArray, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{xs: merge xs, k: k}
	end 'create'

	export function add()
		self.xs.push(Tq.create(1, b: Bx.create(2)))
	end 'add'

	export function go(s Sac.handle) returns Num
		let o = Ko.create(Bx.create(0), n: 0)
		for t in self.xs 'f1'
			o.keep = t.b
			t.b.n = 3
		end 'f1'
		o.keep.n = 7
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let s = spawn Sac.create(Bx.create(0), n: 0)
	let v = spawn Sv.create(TqArray.create(0), k: 0)
	try v.add() otherwise ignore
	let r = try v.go(s.handle) otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-x-arm-stored-then-holder-sent -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-arm-stored-then-holder-sent` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Squ
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeU(x UQ)
		match x 'x1'
			none then break
			have(t) then t.b.n = 9
		end 'x1'
	end 'takeU'
end 'Squ'

function main() returns ExitCode
	let s = spawn Squ.create(0)
	let o = Ko.create(Bx.create(0), n: 0)
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	match u 'x1'
		none then break
		have(t) then o.keep = t.b
	end 'x1'
	try s.takeU(u) otherwise ignore
	o.keep.n = 7
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:58:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa19-x-arm-outer-into-binding-then-sent -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-arm-outer-into-binding-then-sent` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Squ
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeU(x UQ)
		match x 'x1'
			none then break
			have(t) then t.b.n = 9
		end 'x1'
	end 'takeU'
end 'Squ'

function main() returns ExitCode
	let s = spawn Squ.create(0)
	let o = Bx.create(5)
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	match u 'x1'
		none then break
		have(t) then t.b = o
	end 'x1'
	try s.takeU(u) otherwise ignore
	o.n = 1
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:49:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa19-x-arm-param-then-sent -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-arm-param-then-sent` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Squ
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeU(x UQ)
		match x 'x1'
			none then break
			have(t) then t.b.n = 9
		end 'x1'
	end 'takeU'
end 'Squ'

function stash(u UQ, o Ko)
	match u 'x1'
		none then break
		have(t) then o.keep = t.b
	end 'x1'
end 'stash'

function main() returns ExitCode
	let s = spawn Squ.create(0)
	let o = Ko.create(Bx.create(0), n: 0)
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	stash(u, o: o)
	try s.takeU(u) otherwise ignore
	o.keep.n = 7
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:62:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa19-x-arm-callee-local-holder-returned -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-arm-callee-local-holder-returned` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Squ
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeU(x UQ)
		match x 'x1'
			none then break
			have(t) then t.b.n = 9
		end 'x1'
	end 'takeU'
end 'Squ'

function stash(o Ko) returns UQ
	let u = UQ.have(Tq.create(1, b: Bx.create(2)))
	match u 'x1'
		none then break
		have(t) then o.keep = t.b
	end 'x1'
	return u
end 'stash'

function main() returns ExitCode
	let s = spawn Squ.create(0)
	let o = Ko.create(Bx.create(0), n: 0)
	let u = stash(o)
	try s.takeU(u) otherwise ignore
	o.keep.n = 7
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:63:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa19-x-for-stored-then-holder-sent -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-for-stored-then-holder-sent` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sqa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(x TqArray)
		for e in x 'f1'
			e.b.n = 9
		end 'f1'
	end 'takeA'
end 'Sqa'

function main() returns ExitCode
	let s = spawn Sqa.create(0)
	let o = Ko.create(Bx.create(0), n: 0)
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for t in xs 'f1'
		o.keep = t.b
	end 'f1'
	try s.takeA(xs) otherwise ignore
	o.keep.n = 7
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:53:14: 'xs' crosses to the service it is sent to only as the whole of its region, and 'TqArray' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa19-x-for-callee-container-returned -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `x-for-callee-container-returned` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TqArray = Array with Tq

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

service Sqa
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function takeA(x TqArray)
		for e in x 'f1'
			e.b.n = 9
		end 'f1'
	end 'takeA'
end 'Sqa'

function stash(xs TqArray, o Ko) returns TqArray
	for e in xs 'f1'
		o.keep = e.b
	end 'f1'
	return xs
end 'stash'

function mkA() returns TqArray
	let a = TqArray.create(0)
	a.push(Tq.create(1, b: Bx.create(2)))
	return a
end 'mkA'

function main() returns ExitCode
	let s = spawn Sqa.create(0)
	let o = Ko.create(Bx.create(0), n: 0)
	let xs = stash(mkA(), o: o)
	try s.takeA(xs) otherwise ignore
	o.keep.n = 7
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:62:14: 'xs' crosses to the service it is sent to only as the whole of its region, and 'TqArray' is not closed: 'Tq.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa22-nb-none-self-direct -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-none-self-direct` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.k = 5
			have then break
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-have-self-direct -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-have-self-direct` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then break
			have then self.k = 5
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-both-self-direct -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-both-self-direct` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.k = 5
			have then self.k = 5
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-none-self-reassign -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-none-self-reassign` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.u = UQ.none
			have then break
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-have-self-reassign -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-have-self-reassign` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then break
			have then self.u = UQ.none
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-both-self-reassign -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-both-self-reassign` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.u = UQ.none
			have then self.u = UQ.none
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-none-self-callee -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-none-self-callee` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.bump()
			have then break
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-have-self-callee -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-have-self-callee` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then break
			have then self.bump()
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-nb-both-self-callee -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `nb-both-self-callee` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tq)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tq'

service Sv
	var u as UQ
	var k as Num

	static function create(consumes u UQ, k Num) returns Self
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{u: merge u, k: k}
	end 'create'

	function bump()
		self.k = 6
	end 'bump'

	export function go() returns Num
		match self.u 'x1'
			none then self.bump()
			have then self.bump()
		end 'x1'
		return 1
	end 'go'
end 'Sv'

function main() returns ExitCode
	let v = spawn Sv.create(UQ.have(Tq.create(1, b: Bx.create(2))), k: 0)
	let r = try v.go() otherwise panic("send failed")
	_ = await r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa23-p2-call-stored-state -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p2-call-stored-state` of redteamFA23.hand_fa23, in capmodel `reggio/REPORTFA23.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union Ub
	u0
	u1(b Bx)
end 'Ub'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

service Kq
	var n as Num
	var item as Bx

	static function create(n Num, consumes item Bx) returns Self
		return Self{n: n, item: item}
	end 'create'

	export function go(mutates self)
		match mkUb() 'x1'
			u0 then break
			u1(o) then self.item = o.clone()
		end 'x1'
	end 'go'
end 'Kq'

function mkUb() returns Ub
	return Ub.u1(Bx.create(1))
end 'mkUb'

function main() returns ExitCode
	let k = spawn Kq.create(0, item: Bx.create(0))
	try k.go() otherwise ignore
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r0-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r0-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r0-spawn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r0-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	let sk = spawn Sk.create(uV)
	sk.handle.shutdown()
	sk.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r1-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r1-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r1-spawn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r1-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	_ = peekUT(uV)
	let sk = spawn Sk.create(uV)
	sk.handle.shutdown()
	sk.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r2-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r2-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-r2-spawn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-r2-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	_ = peekUT(uV)
	_ = peekUT(uV)
	let sk = spawn Sk.create(uV)
	sk.handle.shutdown()
	sk.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-rl-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-rl-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	var kV = 2 as Num
	while kV != 0 'w1'
		_ = peekUT(u)
		kV = lg(0)
	end 'w1'
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-uq-rl-spawn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-uq-rl-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var k = 2 as Num
	while k != 0 'w1'
		_ = peekUT(uV)
		k = lg(0)
	end 'w1'
	let sk = spawn Sk.create(uV)
	sk.handle.shutdown()
	sk.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-keep-then-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-keep-then-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function keepUT(consumes x UT, mutates h Hd)
	h.u = x
end 'keepUT'

function main() returns ExitCode
	var h = Hd.create(UT.none)
	let uV = UT.have(Tk.create(1))
	keepUT(uV, h: h)
	let s = spawn Sh3.create(0)
	try s.takeH(h) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-holder-read-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-holder-read-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function readHd(x Hd)
end 'readHd'

function main() returns ExitCode
	let h = Hd.create(UT.have(Tk.create(1)))
	readHd(h)
	readHd(h)
	let s = spawn Sh3.create(0)
	try s.takeH(h) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-after-match -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-after-match` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have(z) then break
	end 'x1'
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-other-subject -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-other-subject` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let d = UT.have(Tk.create(7))
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	match d 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-move-twice-branch -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-move-twice-branch` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	if lg(1) != 0 'i1'
		try s.take(u) otherwise ignore
	end 'i1' else 'e2'
		try s.take(u) otherwise ignore
	end 'e2'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-reassign-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-reassign-loop` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		_ = peekUT(u)
		try s.take(u) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-cond-two-locals -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-cond-two-locals` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	_ = peekUT(u)
	_ = peekUT(v)
	let s = spawn Sy.create(0)
	try s.take((u if lg(1) != 0 else v)) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-id-call-send -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `o-id-call-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let c = idUT(u)
	_ = peekUT(c)
	_ = peekUT(c)
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-id-call-then-read -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-id-call-then-read` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let c = idUT(u)
	_ = peekUT(c)
	_ = peekUT(c)
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:48:17: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-fa25-o-id-call-read-first -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-id-call-read-first` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let c = idUT(u)
	_ = peekUT(u)
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:44:17: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-fa25-o-id-result-sent-first -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-id-result-sent-first` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let c = idUT(u)
	_ = peekUT(c)
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	_ = peekUT(c)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:13: use of moved value 'u': its ownership moved to the parameter 'x' of 'idUT', which keeps it
```

<!-- test: model-hand-fa25-o-keep-then-read-sent -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-keep-then-read-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function keepUT(consumes x UT, mutates h Hd)
	h.u = x
end 'keepUT'

function readHd(x Hd)
end 'readHd'

function main() returns ExitCode
	var h = Hd.create(UT.none)
	let uV = UT.have(Tk.create(1))
	keepUT(uV, h: h)
	readHd(h)
	let s = spawn Sh3.create(0)
	try s.takeH(h) otherwise ignore
	readHd(h)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:54:9: use of moved value 'h': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-o-spawn-local-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-spawn-local-twice` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	_ = peekUT(uV)
	_ = spawn Sk.create(uV)
	let t = spawn Sy.create(0)
	try t.take(uV) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:13: use of moved value 'uV': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-o-read-after-send -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-read-after-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-o-send-in-loop -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-send-in-loop` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		_ = peekUT(u)
		try s.take(u) otherwise ignore
		kV = lg(0)
	end 'w1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:18: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-fa25-o-send-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `o-send-twice` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	_ = peekUT(u)
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:13: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-c-plain-part-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-plain-part-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UQ
	none
	have(t Tp)
end 'UQ'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tp'

service Sq
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UQ)
	end 'take'
end 'Sq'

function peekUQ(x UQ)
end 'peekUQ'

function main() returns ExitCode
	let u = UQ.have(Tp.create(1, b: Bx.create(2)))
	peekUQ(u)
	peekUQ(u)
	let s = spawn Sq.create(0)
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:49:13: 'u' crosses to the service it is sent to only as the whole of its region, and 'UQ' is not closed: 'Tp.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa25-c-arm-binding-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-binding-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:35:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-c-arm-binding-spawn -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-binding-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	match uV 'x1'
		none then break
		have then _ = spawn Sk.create(uV)
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:29:37: cannot hand 'uV' to the service the `spawn` starts: 'uV' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-c-arm-field-root -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-field-root` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sh3
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeH(x Hd)
	end 'takeH'
end 'Sh3'

function main() returns ExitCode
	let h = Hd.create(UT.have(Tk.create(1)))
	let s = spawn Sh3.create(0)
	match h.u 'x1'
		none then break
		have then try s.takeH(h) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:43:25: cannot hand 'h' to the service it is sent to: 'h' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-c-arm-cond-subject -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-cond-subject` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	match (u if lg(1) != 0 else v) 'x1'
		none then break
		have then try s.take(v) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:40:24: cannot hand 'v' to the service it is sent to: 'v' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-c-arm-same-var-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-arm-same-var-after` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then _ = peekUT(u)
	end 'x1'
	try s.take(u) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-same-sent -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-cond-same-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-same-spawn -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-cond-same-spawn` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sk
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	_ = peekUT(uV)
	let sk = spawn Sk.create((uV if lg(1) != 0 else uV))
	sk.handle.shutdown()
	sk.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-same-then-send -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-cond-same-then-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = (u if lg(1) != 0 else u)
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:13: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-cond-same-sent-twice -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-cond-same-sent-twice` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:13: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-cond-in-loop-sent -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-cond-in-loop-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	var kV = 2 as Num
	while kV != 0 'w1'
		_ = peekUT(u)
		try s.take((u if lg(1) != 0 else u)) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-match-alt-arms -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-match-alt-arms` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let d = UT.have(Tk.create(7))
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then try s.take(u) otherwise ignore
	end 'x1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-match-alt-then-read -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-match-alt-then-read` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let d = UT.have(Tk.create(7))
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then try s.take(u) otherwise ignore
	end 'x1'
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-match-alt-one-moves -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-match-alt-one-moves` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let d = UT.have(Tk.create(7))
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then _ = peekUT(u)
	end 'x1'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-match-alt-one-moves-then-read -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-match-alt-one-moves-then-read` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let d = UT.have(Tk.create(7))
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then _ = peekUT(u)
	end 'x1'
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:17: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-try-body-then-handler -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-try-body-then-handler` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	try s.take(u) otherwise (sendFailure) 'h1'
		match sendFailure 'x2'
			serviceStopped then _ = peekUT(u)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:43:36: use of moved value 'u': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-c-kept-part-send -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-kept-part-send` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tp is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tp'

service SqP
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeP(x Tp)
	end 'takeP'
end 'SqP'

function peekP(x Tp)
end 'peekP'

function main() returns ExitCode
	let u = Tp.create(1, b: Bx.create(2))
	let kV = u.b
	peekP(u)
	peekP(u)
	let s = spawn SqP.create(0)
	try s.takeP(u) otherwise ignore
	kV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:43:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'Tp' is not closed: 'Tp.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa25-c-kept-part-after-arm -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3200. Model program `c-kept-part-after-arm` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tp is noncopyable
	var n as Num
	var b as Bx

	static function create(n Num, b Bx) returns Self
		return Self{n: n, b: b}
	end 'create'
end 'Tp'

service SqP
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function takeP(x Tp)
	end 'takeP'
end 'SqP'

function peekP(x Tp)
end 'peekP'

function main() returns ExitCode
	let u = Tp.create(1, b: Bx.create(2))
	let kV = u.b
	peekP(u)
	peekP(u)
	let d = UT.have(Tk.create(7))
	match d 'x1'
		none then break
		have then peekP(u)
	end 'x1'
	let s = spawn SqP.create(0)
	try s.takeP(u) otherwise ignore
	kV.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3200: <fragment>:61:14: 'u' crosses to the service it is sent to only as the whole of its region, and 'Tp' is not closed: 'Tp.b' is a plain 'Bx' that other code may still name. Declare 'b' `isolated`, pass a fresh value, or consume the value here
```

<!-- test: model-hand-fa25-c-arm-nobind-send-then-read -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-nobind-send-then-read` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:42:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-c-arm-nobind-send-binding-sibling -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3214. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `c-arm-nobind-send-binding-sibling` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let s = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	return 0
end 'main'
```
```maxoncstderr
error E3214: <fragment>:35:24: cannot hand 'u' to the service it is sent to: 'u' is matched by the arm this call is in, which lends it to its bindings; move it before or after the `match`
```

<!-- test: model-hand-fa25-a-cond-two-vars-picks-second-sent -->
<!-- positions: moved -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `a-cond-two-vars-picks-second-sent` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function lg(x Num) returns Num
	return x
end 'lg'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let v = UT.have(Tk.create(2))
	let s = spawn Sy.create(0)
	_ = peekUT(u)
	_ = peekUT(v)
	try s.take((u if lg(0) != 0 else v)) otherwise ignore
	_ = peekUT(v)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:48:17: use of moved value 'v': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: model-hand-fa25-a-stash-direct -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-stash-direct` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function stashDirect(consumes x UT, mutates h Hd)
	h.u = x
end 'stashDirect'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	var g = Hd.create(UT.none)
	let sy = spawn Sy.create(0)
	match uV 'x1'
		none then break
		have then break
	end 'x1'
	stashDirect(uV, h: g)
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-stash-push -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-stash-push` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias UTArray = Array with UT

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function stashPush(consumes x UT, mutates a UTArray)
	a.push(x)
end 'stashPush'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	var b = UTArray.create(0)
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then break
	end 'x1'
	stashPush(u, a: b)
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-c-read-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-read-only` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function readOnly(x UT) returns Num
	return peekUT(x)
end 'readOnly'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then _ = readOnly(u)
	end 'x1'
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-read-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-read-only` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function readOnly(x UT) returns Num
	return peekUT(x)
end 'readOnly'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then break
	end 'x1'
	_ = readOnly(u)
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-c-read-by-ref -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-read-by-ref` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function viaRead(mutates x UT)
	_ = peekUT(x)
end 'viaRead'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then viaRead(u)
	end 'x1'
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-read-by-ref -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-read-by-ref` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function viaRead(mutates x UT)
	_ = peekUT(x)
end 'viaRead'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then break
	end 'x1'
	viaRead(u)
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-c-read-field -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `c-read-field` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function readHdOnly(h Hd) returns Num
	return peekUT(h.u)
end 'readHdOnly'

function main() returns ExitCode
	let h = Hd.create(UT.have(Tk.create(1)))
	let sy = spawn Sy.create(0)
	match h.u 'x1'
		none then break
		have then _ = readHdOnly(h)
	end 'x1'
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-read-field -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `a-read-field` of redteamFA25.hand_fa25b, in capmodel `reggio/REPORTFA25.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

union UT
	none
	have(t Tk)
end 'UT'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Hd is noncopyable
	var u as UT

	static function create(consumes u UT) returns Self
		return Self{u: u}
	end 'create'
end 'Hd'

service Sy
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

function peekUT(x UT) returns Num
	match x 'x1'
		none then return 0
		have(t) then return t.n
	end 'x1'
end 'peekUT'

function readHdOnly(h Hd) returns Num
	return peekUT(h.u)
end 'readHdOnly'

function main() returns ExitCode
	let h = Hd.create(UT.have(Tk.create(1)))
	let sy = spawn Sy.create(0)
	match h.u 'x1'
		none then break
		have then break
	end 'x1'
	_ = readHdOnly(h)
	sy.handle.shutdown()
	sy.wait()
	return 0
end 'main'
```
```exitcode
0
```
