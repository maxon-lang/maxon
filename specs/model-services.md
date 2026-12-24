---
feature: model-services
status: experimental
keywords: [ownership, service, message, reply]
category: semantics
---

# Services and messages

## Documentation

These cases pin what the compiler does with programs about spawned services, messages and replies: a program it accepts runs and exits 0, and one it
refuses fails to compile with the diagnostics pinned. Each case's prose says what the compiler does and, where the earlier model's
verdict on the same program differs, which rule of `docs/DIFFERENCES.md` makes the two differ.

## Tests

<!-- test: model-finding-z-scc-three-cycle-wait-deep -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `scc-three-cycle-wait-deep` of redteamZ/p8.txt, in capmodel `reggio/REPORTRTZ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sv has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw has stopPolicy Drain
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
	s.stop()
	rV.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/model-services/model-finding-z-scc-three-cycle-wait-deep.maxon:24:2: the message 'm' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'c', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: model-finding-z-scc-three-cycle-wait-deep-reordered -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `scc-three-cycle-wait-deep-reordered` of redteamZ/p8.txt, in capmodel `reggio/REPORTRTZ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Sv has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw has stopPolicy Drain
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
	s.stop()
	rV.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/model-services/model-finding-z-scc-three-cycle-wait-deep-reordered.maxon:24:2: the message 'm' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'c', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: model-finding-z-scc-record-methods -->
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

service Sv has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function ask() returns Num
		return self.n
	end 'ask'
end 'Sv'

service Sw has stopPolicy Drain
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
	s.stop()
	rV.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/model-services/model-finding-z-scc-record-methods.maxon:58:2: the message 'm' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'Kb.m', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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

service S has stopPolicy Drain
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
	sv.stop()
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

service Sf has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(me Sf.handle)
		try me.again(me.clone()) otherwise (sendFailure) 'h1'
			match sendFailure 'x2'
				serviceStopped or
				cancelled then break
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-send-iso-via-fn -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-send-iso-via-fn` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

service Hr2 has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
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
error E3102: specs/model-services/model-hand-ad-k-send-iso-via-fn.maxon:38:14: use of moved value 'tV': its ownership moved to parameter 'tV'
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

service Kq has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	k.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-hc-spawn-in-factory-cycle -->
The compiler refuses it with E3919, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "Services". Model program `hc-spawn-in-factory-cycle` of redteamAD.hand_ad5, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service B has stopPolicy Drain
	var k as Num

	static function create(x Num) returns Self
		return Self{k: x}
	end 'create'
end 'B'

service A has stopPolicy Drain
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
```maxoncstderr
error E3919: specs/model-services/model-hand-ad-hc-spawn-in-factory-cycle.maxon:18:3: 'b2' still holds the owner of a service at this 'return', which would drop it, and a handle of it is kept where it was handed on: move the owner itself there, into a holder that ends it, and keep its handle where it is needed
```

<!-- test: model-hand-ad-d-spawn-in-factory-chain -->
The compiler refuses it with E3919, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "Services". Model program `d-spawn-in-factory-chain` of redteamAD.hand_ad8, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Pl has stopPolicy Drain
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

service Qq has stopPolicy Drain
	var n as Num

	static function create(p Pl.handle) returns Self
		return Self{n: 1}
	end 'create'
end 'Qq'

service Rr has stopPolicy Drain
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
```maxoncstderr
error E3919: specs/model-services/model-hand-ad-d-spawn-in-factory-chain.maxon:34:3: 'qq' still holds the owner of a service at this 'return', which would drop it, and a handle of it is kept where it was handed on: move the owner itself there, into a holder that ends it, and keep its handle where it is needed
error E3919: specs/model-services/model-hand-ad-d-spawn-in-factory-chain.maxon:41:2: 'p' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ae-f-plain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f-plain` of redteamAE.hand_ae3, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Q has stopPolicy Drain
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

service Fw has stopPolicy Drain
	var n as Num

	static function create(o Q.handle) returns Self
		return Self{n: 1}
	end 'create'
end 'Fw'

function main() returns ExitCode
	let q = spawn Q.create(0)
	let fw = spawn Fw.create(q.handle)
	fw.stop()
	q.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ae-h-msg-await -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `h-msg-await` of redteamAE.hand_ae3, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service Q has stopPolicy Drain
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

service Mw has stopPolicy Drain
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
	m.stop()
	q.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/model-services/model-hand-ae-h-msg-await.maxon:27:2: the message 'go' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: model-hand-af-p3-holder-await-payload-direct -->
The model (`core-m3w-fa25`) refuses it by `R5-HOLDWAIT`; the compiler refuses it with E3221. Model program `p3-holder-await-payload-direct` of redteamAF.hand_af11, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

service S2 has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function plain() returns Num
		return 5
	end 'plain'
end 'S2'

service D has stopPolicy Drain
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
error E3221: specs/model-services/model-hand-af-p3-holder-await-payload-direct.maxon:23:2: the message 'go' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: model-hand-af-h5-owned-payload-carries-handle -->
The compiler refuses it with E2013, where the earlier model refused it by `C-WRITE`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `h5-owned-payload-carries-handle` of redteamAF.hand_af7, in capmodel `reggio/REPORTRTAF.txt`.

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

service Fx has stopPolicy Drain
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
error E2013: specs/model-services/model-hand-af-h5-owned-payload-carries-handle.maxon:29:21: 'self.h' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-services/model-hand-af-h5-owned-payload-carries-handle.maxon:29:25: 'q' is borrowed, not owned, so it cannot be moved into field 'h'; use 'q.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-services/model-hand-af-h5-owned-payload-carries-handle.maxon:37:2: 'f' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ag-u1-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u1-none.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u1-none.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u1-none.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-none.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-none.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-none.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3064: specs/model-services/model-hand-ag-u1-none.maxon:87:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ag-u2-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u2-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u2-none.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u2-none.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u2-none.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-none.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-none.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-none.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3919: specs/model-services/model-hand-ag-u2-none.maxon:95:2: 'su' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ag-u3-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u3-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u3-none.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u3-none.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u3-none.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-none.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-none.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-none.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3064: specs/model-services/model-hand-ag-u3-none.maxon:86:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ag-u1-copy -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u1-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u1-copy.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u1-copy.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u1-copy.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-copy.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-copy.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-copy.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3064: specs/model-services/model-hand-ag-u1-copy.maxon:87:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ag-u2-copy -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u2-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u2-copy.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u2-copy.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u2-copy.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-copy.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-copy.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-copy.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3919: specs/model-services/model-hand-ag-u2-copy.maxon:95:2: 'su' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ag-u1-call -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u1-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u1-call.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u1-call.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u1-call.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-call.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-call.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u1-call.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-u1-call.maxon:86:17: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ag-u1-call.maxon:94:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ag-u2-call -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u2-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u2-call.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u2-call.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u2-call.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-call.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-call.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u2-call.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-u2-call.maxon:86:17: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E3919: specs/model-services/model-hand-ag-u2-call.maxon:102:2: 'su' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ag-u3-call -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `u3-call` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-u3-call.maxon:34:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-ag-u3-call.maxon:42:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-u3-call.maxon:56:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-call.maxon:63:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-call.maxon:70:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-u3-call.maxon:75:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-u3-call.maxon:86:17: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ag-u3-call.maxon:93:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ag-j1-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `j1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-j1-none.maxon:32:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-j1-none.maxon:46:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-none.maxon:53:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-none.maxon:60:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-none.maxon:65:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: model-hand-ag-j1-inner-read -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `j1-inner-read` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-j1-inner-read.maxon:32:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-j1-inner-read.maxon:46:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-read.maxon:53:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-read.maxon:60:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-read.maxon:65:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: model-hand-ag-j1-inner-write -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `j1-inner-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Su has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-j1-inner-write.maxon:32:24: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-j1-inner-write.maxon:46:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-write.maxon:53:18: 'tV' borrows part of the match subject and cannot be changed; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-write.maxon:60:17: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ag-j1-inner-write.maxon:65:3: 'tV.n' cannot be changed because 'tV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-j1-inner-write.maxon:78:16: 'j' borrows part of the match subject and cannot be changed; 'Tj' cannot be copied ('Tj' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
```

<!-- test: model-hand-ag-f1-none -->
The compiler refuses it with E2013, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "Services". Model program `f1-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa has stopPolicy Drain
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
```maxoncstderr
error E2013: specs/model-services/model-hand-ag-f1-none.maxon:23:4: 'xs.get(..).n' cannot be changed because 'xs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f1-none.maxon:31:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-ag-f2-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "Services". Model program `f2-none` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Sa has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ag-f2-none.maxon:18:19: 'xs' is borrowed, not owned, so it cannot be moved into field 'xs'; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-f2-none.maxon:31:4: 'xsV.get(..).n' cannot be changed because 'xsV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f2-none.maxon:39:4: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
```

<!-- test: model-hand-ag-f1-copy -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f1-copy` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa has stopPolicy Drain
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
error E2013: specs/model-services/model-hand-ag-f1-copy.maxon:23:4: 'xs.get(..).n' cannot be changed because 'xs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f1-copy.maxon:31:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ag-f1-copy.maxon:33:18: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f1-copy-read -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f1-copy-read` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa has stopPolicy Drain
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
error E2013: specs/model-services/model-hand-ag-f1-copy-read.maxon:23:4: 'xs.get(..).n' cannot be changed because 'xs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f1-copy-read.maxon:31:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ag-f1-copy-read.maxon:33:18: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-f1-copy-write -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f1-copy-write` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa has stopPolicy Drain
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
error E2013: specs/model-services/model-hand-ag-f1-copy-write.maxon:23:4: 'xs.get(..).n' cannot be changed because 'xs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f1-copy-write.maxon:31:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ag-f1-copy-write.maxon:33:18: use of moved value 'xs': it was moved in an earlier iteration of this loop
error E2013: specs/model-services/model-hand-ag-f1-copy-write.maxon:34:3: 'xs.get(..).n' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-ag-f1-send -->
The compiler refuses it with E2013, where the earlier model refused it by `C-RECOVER`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f1-send` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sa has stopPolicy Drain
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
				serviceStopped or
				cancelled then break
			end 'x3'
		end 'h2'
		t.n = 5
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-services/model-hand-ag-f1-send.maxon:23:4: 'xs.get(..).n' cannot be changed because 'xs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f1-send.maxon:31:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ag-f1-send.maxon:33:16: use of moved value 'xs': it was moved in an earlier iteration of this loop
error E2013: specs/model-services/model-hand-ag-f1-send.maxon:39:3: 'xs.get(..).n' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-ag-f2-assign -->
The compiler refuses it with E3900, where the earlier model refused it by `C-WRITE`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `f2-assign` of redteamAG.hand_ag6, in capmodel `reggio/REPORTRTAG.txt`.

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

service Sa has stopPolicy Drain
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
error E3900: specs/model-services/model-hand-ag-f2-assign.maxon:18:19: 'xs' is borrowed, not owned, so it cannot be moved into field 'xs'; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ag-f2-assign.maxon:31:4: 'xsV.get(..).n' cannot be changed because 'xsV' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-services/model-hand-ag-f2-assign.maxon:39:4: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-services/model-hand-ag-f2-assign.maxon:41:3: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-services/model-hand-ag-f2-assign.maxon:42:3: 'h.xs.get(..).n' cannot be changed because 'h' is a let; declare it with 'var'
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

function main() returns ExitCode
	let w = Bx.create(1)
	let k = spawn Sk.create(0)
	try k.take(w) otherwise ignore
	k.stop()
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

function main() returns ExitCode
	var w = Bx.create(1)
	w.n = 4
	let k = spawn Sk.create(0)
	try k.take(w) otherwise ignore
	k.stop()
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

service Sc has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function poke(mutates self)
		self.n = 1
	end 'poke'
end 'Sc'

service Cap1 has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	try k.poke() otherwise (sendFailure) 'h3'
		match sendFailure 'x4'
			serviceStopped or
			cancelled then break
		end 'x4'
	end 'h3'
	try k.takeH(s.handle) otherwise (sendFailure) 'h5'
		match sendFailure 'x6'
			serviceStopped or
			cancelled then try s.poke() otherwise ignore
		end 'x6'
	end 'h5'
	s.stop()
	k.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-p-none-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-none-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-none-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-none-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
```

<!-- test: model-hand-ai-p-none-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-none-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-none-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-none-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-none-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-none-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-none-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-none-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-none-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-none-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-keepin-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-none-none.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-p-keepin-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-none-fb.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-services/model-hand-ai-p-keepin-none-fb.maxon:56:2: use of moved value 'fb': its ownership moved to field 'keep'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: model-hand-ai-p-keepin-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-none-fr.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-keepin-fr-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-fr-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-fr-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-keepin-fr-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-none.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-p-keepin-fr-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-fr-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-fr-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-fb.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-keepin-fr-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-keepin-fr-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-keepin-fr-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-keepin-fr-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-keepin-fr-none-fr.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-services/model-hand-ai-p-keepin-fr-none-fr.maxon:56:2: 'fr.keep.n' lies inside 'fr.keep', which was moved into field 'keep' at line 54; assign 'fr.keep' again first
```

<!-- test: model-hand-ai-p-out-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-out-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
```

<!-- test: model-hand-ai-p-out-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-out-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-out-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-out-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-out-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-out-fr-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-fr-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-out-fr-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-none.maxon:54:14: 'fr.keep' cannot be changed because 'fr' is a let; declare it with 'var'
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-none.maxon:54:26: 'o.keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'o.keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: model-hand-ai-p-out-fr-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-fr-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fb.maxon:54:14: 'fr.keep' cannot be changed because 'fr' is a let; declare it with 'var'
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-fb.maxon:54:26: 'o.keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'o.keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-out-fr-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-out-fr-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:54:14: 'fr.keep' cannot be changed because 'fr' is a let; declare it with 'var'
error E3900: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:54:26: 'o.keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'o.keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-out-fr-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-newin-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-newin-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-newin-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-newin-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-newin-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-newin-none-none.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-p-newin-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-newin-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-newin-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-newin-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-newin-none-fb.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-newin-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-newin-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-newin-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-newin-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-newin-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-newin-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-newin-none-fr.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-newin-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-fieldint-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-fieldint-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-fieldint-none-none.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-none.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-fieldint-none-none.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-none.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-p-fieldint-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-fieldint-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-fieldint-none-fb.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fb.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fb.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fb.maxon:56:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-fieldint-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-fieldint-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-fieldint-none-fr.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fr.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-fieldint-none-fr.maxon:48:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fr.maxon:54:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-p-fieldint-none-fr.maxon:56:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-i-none-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-i-none-none-none.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-i-none-none-none.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-i-none-none-none.maxon:53:2: result of pure function 'Bx.create' must be used
```

<!-- test: model-hand-ai-i-none-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-i-none-none-fb.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-i-none-none-fb.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-i-none-none-fb.maxon:61:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-i-none-none-fr -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `i-none-none-fr` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-i-none-none-fr.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-i-none-none-fr.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-i-none-none-fr.maxon:53:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-i-none-none-fr.maxon:61:2: 'fr.keep.n' cannot be changed because 'fr' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-a-none-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-none-none-none.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-none-none-none.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-a-none-none-none.maxon:53:2: result of pure function 'Bx.create' must be used
error E3064: specs/model-services/model-hand-ai-a-none-none-none.maxon:56:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ai-a-none-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-none-none-fb.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-none-none-fb.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-a-none-none-fb.maxon:62:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-a-push-fb-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-push-fb-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-push-fb-none-none.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-push-fb-none-none.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-a-push-fb-none-none.maxon:60:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-a-push-fb-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-push-fb-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-push-fb-none-fb.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-push-fb-none-fb.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-a-push-fb-none-fb.maxon:60:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3102: specs/model-services/model-hand-ai-a-push-fb-none-fb.maxon:62:2: use of moved value 'fb': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: model-hand-ai-a-push-new-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-push-new-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-push-new-none-none.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-push-new-none-none.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-a-push-new-none-none.maxon:53:2: result of pure function 'Bx.create' must be used
error E2013: specs/model-services/model-hand-ai-a-push-new-none-none.maxon:60:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
```

<!-- test: model-hand-ai-a-push-new-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a-push-new-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-a-push-new-none-fb.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-a-push-new-none-fb.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-a-push-new-none-fb.maxon:60:14: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-a-push-new-none-fb.maxon:62:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-ia-none-none-none -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `ia-none-none-none` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-ia-none-none-none.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-ia-none-none-none.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-ia-none-none-none.maxon:53:2: result of pure function 'Bx.create' must be used
error E3064: specs/model-services/model-hand-ai-ia-none-none-none.maxon:56:2: result of pure function 'Array.create' must be used
```

<!-- test: model-hand-ai-ia-none-none-fb -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `ia-none-none-fb` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-ia-none-none-fb.maxon:29:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-ia-none-none-fb.maxon:47:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E2013: specs/model-services/model-hand-ai-ia-none-none-fb.maxon:62:2: 'fb.n' cannot be changed because 'fb' is a let; declare it with 'var'
```

<!-- test: model-hand-ai-p-loop-carry-out -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `p-loop-carry-out` of redteamAI.hand_ai3, in capmodel `reggio/REPORTRTAI.txt`.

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

service Sv3 has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-ai-p-loop-carry-out.maxon:24:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-loop-carry-out.maxon:42:15: 'o' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = o.clone()', or change the subject itself instead of a binding of it
error E3064: specs/model-services/model-hand-ai-p-loop-carry-out.maxon:55:2: result of pure function 'Bx.create' must be used
error E3900: specs/model-services/model-hand-ai-p-loop-carry-out.maxon:64:22: 'o' is borrowed, not owned, so it cannot be moved into parameter 'w'; use 'o.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-services/model-hand-ai-p-loop-carry-out.maxon:66:3: 'keepc.n' cannot be changed because 'keepc' is a let; declare it with 'var'
```

<!-- test: model-hand-aj-send-closure -->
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

service Sw has stopPolicy Drain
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
	s.stop()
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
error E3102: specs/model-services/model-hand-aj-send-closure.maxon:48:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-ap-a1-param-idcall-send -->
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

service Sy has stopPolicy Drain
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
	s.stop()
end 'fwdSend'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	fwdSend(u)
	_ = peekUT(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-ap-a1-param-idcall-send.maxon:48:13: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-ap-a1-param-idcall-send-tk -->
The model (`core-m3w-fa25`) refuses it by `C-RECOVER`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `a1-param-idcall-send-tk` of redteamAP.hand_ap1, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service Sv3 has stopPolicy Drain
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
	s.stop()
end 'fwdSendTk'

function main() returns ExitCode
	let t = Tk.create(1)
	fwdSendTk(t)
	eatTk(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-ap-a1-param-idcall-send-tk.maxon:39:8: use of moved value 't': its ownership moved to parameter 'x'
```

<!-- test: model-hand-ap-a1-pick-send -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-a1-pick-send.maxon:48:13: use of moved value 'u': its ownership moved to parameter 'x'
error E3102: specs/model-services/model-hand-ap-a1-pick-send.maxon:49:13: use of moved value 'v': its ownership moved to parameter 'y'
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

service SAr has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-g1-closed-arr-local-kept -->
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

service SAr has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-g1-closed-arr-local-kept.maxon:42:2: use of moved value 'a': its ownership moved to parameter 'xs'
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

service SQi has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-h7-before-alias -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-h7-before-alias.maxon:35:8: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-ap-h7-before-alias-v -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-h7-before-alias-v.maxon:40:8: use of moved value 'v': its ownership moved to parameter 'y'
```

<!-- test: model-hand-ap-h14-for-lend-root -->
The compiler refuses it with E2013, where the earlier model refused it by `C-RECOVER`, by the rule of docs/DIFFERENCES.md "`for` loops". Model program `h14-for-lend-root` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

service SaT has stopPolicy Drain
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
error E2013: specs/model-services/model-hand-ap-h14-for-lend-root.maxon:26:2: 'a' cannot be changed because 'a' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ap-h14-for-lend-root.maxon:29:14: use of moved value 'a': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-lend-other -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-h14-for-lend-other.maxon:35:14: use of moved value 'u': it was moved in an earlier iteration of this loop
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

service Sh3 has stopPolicy Drain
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
	t.stop()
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

service SaT has stopPolicy Drain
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
	var last = 0 as Num
	for e in a 'f1'
		last = e.n
	end 'f1'
	try t.take(a) otherwise ignore
	t.stop()
	if last != 1 then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-h14-for-two-arrays -->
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

service SaT has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-h14-for-two-arrays.maxon:30:14: use of moved value 'b': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ap-h14-for-over-cond -->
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

service SaT has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-h14-for-over-cond.maxon:35:14: use of moved value 'b': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ap-h14-for-in-holder -->
The compiler refuses it with E3900, where the earlier model refused it by `C-RECOVER`, by the rule of docs/DIFFERENCES.md "`for` loops". Model program `h14-for-in-holder` of redteamAP.hand_ap2, in capmodel `reggio/REPORTRTAP.txt`.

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

service SAr2 has stopPolicy Drain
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
error E3900: specs/model-services/model-hand-ap-h14-for-in-holder.maxon:18:20: 'arr' is borrowed, not owned, so it cannot be moved into field 'arr'; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ap-h14-for-in-holder.maxon:34:4: 'h.arr' cannot be changed because 'h' is a let; declare it with 'var'
error E3102: specs/model-services/model-hand-ap-h14-for-in-holder.maxon:37:14: use of moved value 'h': it was moved in an earlier iteration of this loop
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

service Sy has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-w1-while-outer -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-w1-while-outer.maxon:36:14: use of moved value 'u': it was moved in an earlier iteration of this loop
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

service Sy has stopPolicy Drain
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
	s.stop()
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

service Sy has stopPolicy Drain
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Bp has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes x UT)
		let s = spawn Sy.create(0)
		try s.take(x) otherwise ignore
		s.stop()
	end 'go'
end 'Bp'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let b = spawn Bp.create(0)
	try b.go(u) otherwise ignore
	b.stop()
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

service Sy has stopPolicy Drain
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Bp has stopPolicy Drain
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export function go(consumes x UT)
		let s = spawn Sy.create(0)
		let y = idUT(x)
		try s.take(y) otherwise ignore
		s.stop()
	end 'go'
end 'Bp'

function idUT(consumes x UT) returns UT
	return x
end 'idUT'

function main() returns ExitCode
	let u = UT.have(Tk.create(1))
	let b = spawn Bp.create(0)
	try b.go(u) otherwise ignore
	b.stop()
	return 0
end 'main'
```
```exitcode
0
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

service Sy has stopPolicy Drain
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
	s.stop()
end 'rec'

function main() returns ExitCode
	rec(2)
	return 0
end 'main'
```
```exitcode
0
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

service Sh3 has stopPolicy Drain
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
	t.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-m1-cond-lend-leaf -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-m1-cond-lend-leaf.maxon:47:13: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ap-m1-cond-lend-both -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ap-m1-cond-lend-both.maxon:47:13: use of moved value 'u': its ownership moved to parameter 'x'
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

service Sy has stopPolicy Drain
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
	s.stop()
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

service Sy has stopPolicy Drain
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
	s.stop()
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

service Sh3 has stopPolicy Drain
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
	t.stop()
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

service Sh3 has stopPolicy Drain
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
	if peekUT(c) < 0 then panic("unreachable")
	try t.takeH(h) otherwise ignore
	try t.takeH(g) otherwise ignore
	t.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ap-k1-cond-two-args-same-sent -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k1-cond-two-args-same-sent` of redteamAP.hand_ap5, in capmodel `reggio/REPORTRTAP.txt`.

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

service Sh3 has stopPolicy Drain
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
error E3900: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:21:18: 'u' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:40:2: 'h.u' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:40:8: 'x' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:41:2: 'g.u' cannot be changed because 'g' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:41:8: 'y' is borrowed, not owned, so it cannot be moved into field 'u'; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3102: specs/model-services/model-hand-ap-k1-cond-two-args-same-sent.maxon:49:40: use of moved value 'uV': its ownership moved to the result of a conditional or match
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

service Sy has stopPolicy Drain
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Sh3 has stopPolicy Drain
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
	s.stop()
	t.stop()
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

service Sy has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-m7-cond-arm-moves-and-reads -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-m7-cond-arm-moves-and-reads.maxon:47:13: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-ar-m8-cond-in-loop-moved-once -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m8-cond-in-loop-moved-once` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-m8-cond-in-loop-moved-once.maxon:36:12: use of moved value 'u': it was moved in an earlier iteration of this loop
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

service Sy has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-m10-cond-arm-twice-in-arm -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "No two names reach one place in a call". Model program `m10-cond-arm-twice-in-arm` of redteamAR.hand_ar1, in capmodel `reggio/REPORTRTAR.txt`.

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

service Sy has stopPolicy Drain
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
error E3900: specs/model-services/model-hand-ar-m10-cond-arm-twice-in-arm.maxon:32:9: 'x' is borrowed, not owned, so it cannot be moved into the return value; 'UT' cannot be copied ('UT' holds 'Tk' in the payload 't' of its case 'have'; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3919: specs/model-services/model-hand-ar-m10-cond-arm-twice-in-arm.maxon:39:2: 's' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-ar-m11-cond-read-then-arm -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-m11-cond-read-then-arm.maxon:45:14: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-ar-l1-cond-loop-once -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l1-cond-loop-once` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-l1-cond-loop-once.maxon:36:15: use of moved value 'u': it was moved in an earlier iteration of this loop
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

service Sy has stopPolicy Drain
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
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ar-l3-cond-loop-conditional-refill -->
The compiler refuses it with E3102, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `l3-cond-loop-conditional-refill` of redteamAR.hand_ar3, in capmodel `reggio/REPORTRTAR.txt`.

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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-l3-cond-loop-conditional-refill.maxon:36:15: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ar-l4-cond-two-vars-one-arm -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-l4-cond-two-vars-one-arm.maxon:36:13: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ar-l5-cond-var-then-field-read -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-ar-l5-cond-var-then-field-read.maxon:42:13: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa15-e10-message-twice -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `e10-message-twice` of redteamFA15.hand_fa15a, in capmodel `reggio/REPORTFA15.txt`.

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

service Kt has stopPolicy Drain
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
			serviceStopped or
			cancelled then break
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-services/model-hand-fa15-e10-message-twice.maxon:27:21: 'o' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'o.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-services/model-hand-fa15-e10-message-twice.maxon:31:21: 'o' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'o.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3919: specs/model-services/model-hand-fa15-e10-message-twice.maxon:47:2: 'k' still holds the owner of a service at this 'return', which would drop it, but an owner ends its service and is never dropped: end it with 'stop()', or move it on
```

<!-- test: model-hand-fa15-c21-unique-spawn -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "Services". Model program `c21-unique-spawn` of redteamFA15.hand_fa15c, in capmodel `reggio/REPORTFA15.txt`.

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

service Sk has stopPolicy Drain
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
```maxoncstderr
error E3900: specs/model-services/model-hand-fa15-c21-unique-spawn.maxon:21:18: 'x' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-services/model-hand-fa15-c21-unique-spawn.maxon:29:37: 'tV' is borrowed, not owned, so it cannot be moved into parameter 'x'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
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

service Sr has stopPolicy Drain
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
	s.stop()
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

service Kq has stopPolicy Drain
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
	k.stop()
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

service Sy has stopPolicy Drain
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
	s.stop()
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

service Sk has stopPolicy Drain
	var u as UT

	static function create(consumes x UT) returns Self
		return Self{u: x}
	end 'create'
end 'Sk'

function main() returns ExitCode
	let uV = UT.have(Tk.create(1))
	let sk = spawn Sk.create(uV)
	sk.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.stop()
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

service Sk has stopPolicy Drain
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
	if peekUT(uV) < 0 then panic("unreachable")
	let sk = spawn Sk.create(uV)
	sk.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.stop()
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

service Sk has stopPolicy Drain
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
	if peekUT(uV) < 0 then panic("unreachable")
	if peekUT(uV) < 0 then panic("unreachable")
	let sk = spawn Sk.create(uV)
	sk.stop()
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

service Sy has stopPolicy Drain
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
		if peekUT(u) < 0 then panic("unreachable")
		kV = lg(0)
	end 'w1'
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	s.stop()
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

service Sk has stopPolicy Drain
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
		if peekUT(uV) < 0 then panic("unreachable")
		k = lg(0)
	end 'w1'
	let sk = spawn Sk.create(uV)
	sk.stop()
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

service Sh3 has stopPolicy Drain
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
	s.stop()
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

service Sh3 has stopPolicy Drain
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
	s.stop()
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

service Sy has stopPolicy Drain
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
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	match d 'x1'
		none then break
		have then try s.take(u) otherwise ignore
	end 'x1'
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	if lg(1) != 0 'i1'
		try s.take(u) otherwise ignore
	end 'i1' else 'e2'
		try s.take(u) otherwise ignore
	end 'e2'
	s.stop()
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

service Sy has stopPolicy Drain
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
		if peekUT(u) < 0 then panic("unreachable")
		try s.take(u) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	if peekUT(v) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take((u if lg(1) != 0 else v)) otherwise ignore
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(c) < 0 then panic("unreachable")
	if peekUT(c) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-o-id-call-then-read -->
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

service Sy has stopPolicy Drain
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
	if peekUT(c) < 0 then panic("unreachable")
	if peekUT(c) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	if peekUT(u) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-id-call-then-read.maxon:45:12: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-id-call-read-first -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(c) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-id-call-read-first.maxon:41:12: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-id-result-sent-first -->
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

service Sy has stopPolicy Drain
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
	if peekUT(c) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	if peekUT(c) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-id-result-sent-first.maxon:43:13: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-keep-then-read-sent -->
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

service Sh3 has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-fa25-o-keep-then-read-sent.maxon:49:9: use of moved value 'h': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-spawn-local-twice -->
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

service Sy has stopPolicy Drain
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
	export function take(x UT)
	end 'take'
end 'Sy'

service Sk has stopPolicy Drain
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
	if peekUT(uV) < 0 then panic("unreachable")
	_ = spawn Sk.create(uV)
	let t = spawn Sy.create(0)
	try t.take(uV) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-spawn-local-twice.maxon:47:13: use of moved value 'uV': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-read-after-send -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	if peekUT(u) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-read-after-send.maxon:39:12: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-o-send-in-loop -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-fa25-o-send-in-loop.maxon:43:14: use of moved value 'u': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-fa25-o-send-twice -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	let s = spawn Sy.create(0)
	try s.take(u) otherwise ignore
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-o-send-twice.maxon:39:13: use of moved value 'u': its ownership moved to parameter 'x'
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

service Sy has stopPolicy Drain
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
	var seen = 0 as Num
	match u 'x1'
		none then break
		have then seen = peekUT(u)
	end 'x1'
	if seen < 0 then panic("unreachable")
	try s.take(u) otherwise ignore
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	s.stop()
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

service Sk has stopPolicy Drain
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
	if peekUT(uV) < 0 then panic("unreachable")
	let sk = spawn Sk.create((uV if lg(1) != 0 else uV))
	sk.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-cond-same-then-send -->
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

service Sy has stopPolicy Drain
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
error E3102: specs/model-services/model-hand-fa25-a-cond-same-then-send.maxon:35:13: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa25-a-cond-same-sent-twice -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	try s.take((u if lg(1) != 0 else u)) otherwise ignore
	try s.take(u) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-a-cond-same-sent-twice.maxon:43:13: use of moved value 'u': its ownership moved to the result of a conditional or match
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

service Sy has stopPolicy Drain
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
		if peekUT(u) < 0 then panic("unreachable")
		try s.take((u if lg(1) != 0 else u)) otherwise ignore
		u = UT.have(Tk.create(2))
		kV = lg(0)
	end 'w1'
	s.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then try s.take(u) otherwise ignore
	end 'x1'
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-match-alt-then-read -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then try s.take(u) otherwise ignore
	end 'x1'
	if peekUT(u) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-a-match-alt-then-read.maxon:43:12: use of moved value 'u': its ownership moved to parameter 'x'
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	var seen = 0 as Num
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then seen = peekUT(u)
	end 'x1'
	if seen < 0 then panic("unreachable")
	s.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa25-a-match-alt-one-moves-then-read -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	var seen = 0 as Num
	match d 'x1'
		none then try s.take(u) otherwise ignore
		have then seen = peekUT(u)
	end 'x1'
	if seen < 0 then panic("unreachable")
	if peekUT(u) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-a-match-alt-one-moves-then-read.maxon:45:12: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-a-try-body-then-handler -->
The compiler refuses it with E3064, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `a-try-body-then-handler` of redteamFA25.hand_fa25, in capmodel `reggio/REPORTFA25.txt`.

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

service Sy has stopPolicy Drain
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
			serviceStopped or
			cancelled then _ = peekUT(u)
		end 'x2'
	end 'h1'
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/model-services/model-hand-fa25-a-try-body-then-handler.maxon:37:2: result of pure function 'peekUT' must be used
error E3102: specs/model-services/model-hand-fa25-a-try-body-then-handler.maxon:41:30: use of moved value 'u': its ownership moved to parameter 'x'
```

<!-- test: model-hand-fa25-a-cond-two-vars-picks-second-sent -->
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

service Sy has stopPolicy Drain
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
	if peekUT(u) < 0 then panic("unreachable")
	if peekUT(v) < 0 then panic("unreachable")
	try s.take((u if lg(0) != 0 else v)) otherwise ignore
	if peekUT(v) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-services/model-hand-fa25-a-cond-two-vars-picks-second-sent.maxon:45:12: use of moved value 'v': its ownership moved to the result of a conditional or match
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

service Sy has stopPolicy Drain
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
	sy.stop()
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

service Sy has stopPolicy Drain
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
	sy.stop()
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

service Sy has stopPolicy Drain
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
	var seen = 0 as Num
	match u 'x1'
		none then break
		have then seen = readOnly(u)
	end 'x1'
	if seen < 0 then panic("unreachable")
	sy.stop()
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

service Sy has stopPolicy Drain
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
	if readOnly(u) < 0 then panic("unreachable")
	sy.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(x) < 0 then panic("unreachable")
end 'viaRead'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then viaRead(u)
	end 'x1'
	sy.stop()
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

service Sy has stopPolicy Drain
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
	if peekUT(x) < 0 then panic("unreachable")
end 'viaRead'

function main() returns ExitCode
	var u = UT.have(Tk.create(1))
	let sy = spawn Sy.create(0)
	match u 'x1'
		none then break
		have then break
	end 'x1'
	viaRead(u)
	sy.stop()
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

service Sy has stopPolicy Drain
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
	var seen = 0 as Num
	match h.u 'x1'
		none then break
		have then seen = readHdOnly(h)
	end 'x1'
	if seen < 0 then panic("unreachable")
	sy.stop()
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

service Sy has stopPolicy Drain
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
	if readHdOnly(h) < 0 then panic("unreachable")
	sy.stop()
	return 0
end 'main'
```
```exitcode
0
```
