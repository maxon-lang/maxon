---
feature: model-regions
status: experimental
keywords: [ownership, frozen, record]
category: semantics
---

# Records and frozen data

## Documentation

These cases pin what the compiler does with programs about records, frozen data and the ownership of their fields: a program it accepts runs and exits 0, and one it
refuses fails to compile with the diagnostics pinned. Each case's prose says what the compiler does and, where the earlier model's
verdict on the same program differs, which rule of `docs/DIFFERENCES.md` makes the two differ.

## Tests

<!-- test: model-finding-n-c1-no-throw -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `C1-no-throw` of redteamN/cand1.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd13
	var t as Tk13

	static function create(consumes t Tk13) returns Self
		return Self{t: t}
	end 'create'
end 'Hd13'

type Rd13
	var bytes as Bt13
	var pos as Num

	static function create(bytes Bt13, pos Num) returns Self
		return Self{bytes: bytes.clone(), pos: pos}
	end 'create'
end 'Rd13'

type Tk13 is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk13'

type Bt13
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bt13'

function nowT13(tV Tk13) returns Num
	return tV.n
end 'nowT13'

function keepX13(h Hd13, tV Tk13, c Num)
end 'keepX13'

function pickT13(tV Tk13, c Num) returns Tk13
	return Tk13.create(5)
end 'pickT13'

function f13_3(p0 Tk13, p1 Rd13, p2 Hd13, c Num) returns Rd13
	keepX13(p2, tV: pickT13(p0, c: c), c: 0)
	return p1.clone()
end 'f13_3'

function main() returns ExitCode
	let a13x0 = Tk13.create(7)
	let a13x1 = Rd13.create(Bt13.create(7), pos: 0)
	let a13x2 = Hd13.create(Tk13.create(7))
	if f13_3(a13x0, p1: a13x1, p2: a13x2, c: 1).bytes.b < 0 then panic("unreachable")
	if nowT13(a13x2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-c1-min -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `C1-min` of redteamN/cand1.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function keepX(h Hd, tV Tk)
end 'keepX'

function pickT(tV Tk) returns Tk
	return Tk.create(5)
end 'pickT'

function f(p0 Tk, p2 Hd)
	keepX(p2, tV: pickT(p0))
end 'f'

function main() returns ExitCode
	let a0 = Tk.create(7)
	let a2 = Hd.create(Tk.create(7))
	f(a0, p2: a2)
	if nowT(a2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v1-main-direct -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V1-main-direct` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function keepX(h Hd, tV Tk)
end 'keepX'

function pickT(tV Tk) returns Tk
	return Tk.create(5)
end 'pickT'

function main() returns ExitCode
	let a0 = Tk.create(7)
	let a2 = Hd.create(Tk.create(7))
	keepX(a2, tV: pickT(a0))
	if nowT(a2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v2-fresh-arg -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V2-fresh-arg` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function keepX(h Hd, tV Tk)
end 'keepX'

function main() returns ExitCode
	let a2 = Hd.create(Tk.create(7))
	keepX(a2, tV: Tk.create(1))
	if nowT(a2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v3-no-read-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V3-no-read-after` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function keepX(h Hd, tV Tk)
end 'keepX'

function pickT(tV Tk) returns Tk
	return Tk.create(5)
end 'pickT'

function f(p0 Tk, p2 Hd)
	keepX(p2, tV: pickT(p0))
end 'f'

function main() returns ExitCode
	let a0 = Tk.create(7)
	let a2 = Hd.create(Tk.create(7))
	f(a0, p2: a2)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v4-no-f -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V4-no-f` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function main() returns ExitCode
	let a2 = Hd.create(Tk.create(7))
	if nowT(a2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v5-call-only-f-no-pick -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V5-call-only-f-no-pick` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function keepX(h Hd, tV Tk)
end 'keepX'

function f(p0 Tk, p2 Hd)
	keepX(p2, tV: p0)
end 'f'

function main() returns ExitCode
	let a0 = Tk.create(7)
	let a2 = Hd.create(Tk.create(7))
	f(a0, p2: a2)
	if nowT(a2.t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v6-tk-only -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V6-tk-only` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function keepX(t Tk)
end 'keepX'

function pickT(t Tk) returns Tk
	return Tk.create(5)
end 'pickT'

function main() returns ExitCode
	let a0 = Tk.create(7)
	keepX(pickT(a0))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-n-v7-use-a0-after -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `V7-use-a0-after` of redteamN/cand1b.txt, in capmodel `reggio/REPORTRTN.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Hd
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Hd'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function nowT(tV Tk) returns Num
	return tV.n
end 'nowT'

function keepX(h Hd, tV Tk)
end 'keepX'

function pickT(tV Tk) returns Tk
	return Tk.create(5)
end 'pickT'

function f(p0 Tk, p2 Hd)
	keepX(p2, tV: pickT(p0))
end 'f'

function main() returns ExitCode
	let a0 = Tk.create(7)
	let a2 = Hd.create(Tk.create(7))
	f(a0, p2: a2)
	if nowT(a0) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-r-r6-unique-in-array-for-window-a-for-over-unique-elements-is-a-window-t -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `R6-unique-in-array-for-window: a for over unique elements is a window; the builder is handed an outer plain record` of redteamR/holes6.txt, in capmodel `reggio/REPORTRTR.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias Tk2Array = Array with Tk2

type Bytes
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bytes'

type Reader
	var bytes as Bytes
	var pos as Num

	static function create(bytes Bytes, pos Num) returns Self
		return Self{bytes: bytes.clone(), pos: pos}
	end 'create'
end 'Reader'

type Tk2 is noncopyable
	var bytes as Bytes
	var n as Num

	static function create(bytes Bytes, n Num) returns Self
		return Self{bytes: bytes.clone(), n: n}
	end 'create'
end 'Tk2'

function mkr(bV Bytes) returns Num
	if Reader.create(bV, pos: 0).bytes.b < 0 then panic("unreachable")
	return 0
end 'mkr'

function main() returns ExitCode
	if Bytes.create(7).b < 0 then panic("unreachable")
	var ta = Tk2Array.create(0)
	ta.push(Tk2.create(Bytes.create(1), n: 0))
	for t in ta 'f1'
		if mkr(t.bytes) < 0 then panic("unreachable")
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-s-k2-cond-of-bytes-two-holders-the-same-with-a-plain-cond-of-two-mixed-v -->
The compiler refuses it with E3900, where the earlier model refused it by `R4-ARG`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `K2-cond-of-bytes-two-holders: the same with a plain cond of two mixed values` of redteamS/h_ks.txt, in capmodel `reggio/REPORTRTS.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bytes
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bytes'

type Two
	var x as Bytes
	var y as Bytes

	static function create(x Bytes, y Bytes) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Two'

function f(a Bytes, bV Bytes, c Bytes, j Num)
	let h1 = Two.create(a, y: c)
	let h2 = Two.create(a, y: bV)
	let v = (h1.x if j != 0 else h2.x)
	v.b = 9
end 'f'

function main() returns ExitCode
	let fb = freeze(Bytes.create(1))
	let ma = Bytes.create(2)
	let mc = Bytes.create(3)
	f(ma, bV: fb, c: mc, j: 0)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-finding-s-k2-cond-of-bytes-two-holders-the-same-with-a-plain-cond-of-two-mixed-v.maxon:17:18: 'x' is borrowed, not owned, so it cannot be moved into field 'x'; use 'x.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-finding-s-k2-cond-of-bytes-two-holders-the-same-with-a-plain-cond-of-two-mixed-v.maxon:17:24: 'y' is borrowed, not owned, so it cannot be moved into field 'y'; use 'y.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-regions/model-finding-s-k2-cond-of-bytes-two-holders-the-same-with-a-plain-cond-of-two-mixed-v.maxon:25:2: 'v.b' cannot be changed because 'v' is a let; declare it with 'var'
```

<!-- test: model-finding-s-u1-unique-into-holder-then-reuse-a-callee-moves-its-unique-parameter-i -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `U1-unique-into-holder-then-reuse: a callee moves its unique parameter into a holder; the caller uses the token after` of redteamS/h_uniq.txt, in capmodel `reggio/REPORTRTS.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Th
	var t as Tk
	var pos as Num

	static function create(consumes t Tk, pos Num) returns Self
		return Self{t: t, pos: pos}
	end 'create'
end 'Th'

function view(consumes tV Tk) returns Num
	var h = Th.create(tV, pos: 0)
	h.pos = 1
	return 0
end 'view'

function main() returns ExitCode
	let tV = Tk.create(1)
	if view(tV) < 0 then panic("unreachable")
	let ignored1 = tV.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-finding-s-u1-unique-into-holder-then-reuse-a-callee-moves-its-unique-parameter-i.maxon:30:17: use of moved value 'tV': its ownership moved to parameter 'tV'
```

<!-- test: model-finding-s-u2-unique-lent-read-a-callee-only-reads-its-unique-parameter-the-calle -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `U2-unique-lent-read: a callee only reads its unique parameter; the caller reuses it` of redteamS/h_uniq.txt, in capmodel `reggio/REPORTRTS.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function look(t Tk) returns Num
	return t.n
end 'look'

function main() returns ExitCode
	let t = Tk.create(1)
	if look(t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-s-u3-unique-in-holder-two-calls-two-calls-each-moving-the-token-into-a-h -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `U3-unique-in-holder-two-calls: two calls, each moving the token into a holder` of redteamS/h_uniq.txt, in capmodel `reggio/REPORTRTS.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Th
	var t as Tk
	var pos as Num

	static function create(consumes t Tk, pos Num) returns Self
		return Self{t: t, pos: pos}
	end 'create'
end 'Th'

function view(consumes tV Tk) returns Num
	var h = Th.create(tV, pos: 0)
	h.pos = 1
	return 0
end 'view'

function main() returns ExitCode
	let tV = Tk.create(1)
	if view(tV) < 0 then panic("unreachable")
	if view(tV) < 0 then panic("unreachable")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-finding-s-u3-unique-in-holder-two-calls-two-calls-each-moving-the-token-into-a-h.maxon:30:10: use of moved value 'tV': its ownership moved to parameter 'tV'
```

<!-- test: model-finding-s-u7-unique-returned-through-holder-the-holder-is-returned-and-the-token -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `U7-unique-returned-through-holder: the holder is returned and the token read out by the caller twice` of redteamS/h_uniq.txt, in capmodel `reggio/REPORTRTS.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Th
	var t as Tk
	var pos as Num

	static function create(consumes t Tk, pos Num) returns Self
		return Self{t: t, pos: pos}
	end 'create'
end 'Th'

function wrap(consumes tV Tk) returns Th
	return Th.create(tV, pos: 0)
end 'wrap'

function main() returns ExitCode
	let tV = Tk.create(1)
	let h = wrap(tV)
	if h.t.n != 1 then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-y-y2-ctl-plain-same -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `Y2-ctl-plain-same` of redteamY/min6.txt, in capmodel `reggio/REPORTRTY.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bt
	var b as Num

	static function create(b Num) returns Self
		return Self{b: b}
	end 'create'
end 'Bt'

type Plain
	var h as Bt

	static function create(h Bt) returns Self
		return Self{h: h.clone()}
	end 'create'
end 'Plain'

function leak(p Plain) returns Bt
	return p.h.clone()
end 'leak'

function main() returns ExitCode
	let x = Plain.create(Bt.create(1))
	var a = leak(x)
	a.b = 5
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-aa-polyrec-record-in-state -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `polyrec-record-in-state` of redteamAA/p4.txt, in capmodel `reggio/REPORTRTAA.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-report-ab-inline-1 -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `inline-1` of reggio/REPORTRTAB.txt, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ad-f -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f` of redteamAD/t1.txt, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(0) as Tok
	keepLocal(t)
	keepLocal(t)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-finding-ae-frozen-field-iso-recv-call-writes-outer -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `frozen-field-iso-recv-call-writes-outer` of redteamAE/p19.txt, in capmodel `reggio/REPORTRTAE.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Cnt
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'
end 'Cnt'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function touch(mutates c Cnt)
		c.k = 3
	end 'touch'
end 'Bx'

type Hd
	var item as Bx

	static function create(consumes item Bx) returns Self
		return Self{item: item}
	end 'create'
end 'Hd'

function main() returns ExitCode
	let h = Hd.create(Bx.create(1)) as Hd
	let fh = freeze(h)
	var c = Cnt.create(0)
	fh.item.touch(c)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-s-freeze-box-with-nothing -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `s-freeze-box-with-nothing` of redteamAB.hand_ab5, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(0) as Box
	_ = freeze(b)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ab-fz-clone-linear-field-of-nonlinear -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `fz-clone-linear-field-of-nonlinear` of redteamAB.hand_ab8, in capmodel `reggio/REPORTRTAB.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(0)
	_ = b.clone()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-ub-iter-over-array-of-lin -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ub-iter-over-array-of-lin` of redteamAC.hand_ac1, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias BoxArray = Array with Box

type Box
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = BoxArray.create(0)
	var ran = false
	for _ in a 'f1'
		ran = true
	end 'f1'
	if ran then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ac-cond-fresh-arm-effect -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `cond-fresh-arm-effect` of redteamAC.hand_ac6, in capmodel `reggio/REPORTRTAC.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

function side() returns Num
	return 1
end 'side'

function main() returns ExitCode
	_ = (side() if 1 != 0 else side())
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-local-isolated-once -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-local-isolated-once` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(0) as Tok
	keepLocal(t)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-local-isolated-then-read -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-local-isolated-then-read` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function rd(t Tok) returns Num
	return t.n
end 'rd'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(0) as Tok
	keepLocal(t)
	if rd(t) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-var-isolated-twice -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-var-isolated-twice` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepVar(t Tok)
end 'keepVar'

function main() returns ExitCode
	let t = Tok.create(0) as Tok
	keepVar(t)
	keepVar(t)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-plain-twice -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-plain-twice` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(0)
	keepLocal(t)
	keepLocal(t)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-arr -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-arr` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TokArray = Array with Tok

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepArr(consumes t Tok)
	var xs = TokArray.create(0)
	xs.push(t)
end 'keepArr'

function main() returns ExitCode
	let t = Tok.create(0) as Tok
	keepArr(t)
	keepArr(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-ad-k-arr.maxon:22:10: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-ad-k-cell -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `k-cell` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

type Cell
	var t as Tok

	static function create(consumes t Tok) returns Self
		return Self{t: t}
	end 'create'
end 'Cell'

function keepCell(consumes tV Tok)
	if Cell.create(tV).t.n < 0 then panic("unreachable")
end 'keepCell'

function main() returns ExitCode
	let tV = Tok.create(0) as Tok
	keepCell(tV)
	keepCell(tV)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-ad-k-cell.maxon:27:11: use of moved value 'tV': its ownership moved to parameter 'tV'
```

<!-- test: model-hand-ad-k-cond -->
The compiler refuses it with E3102, where the earlier model refused it by `C-HOLDER`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-cond` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function lg(x Num) returns Num
	return x
end 'lg'

function rd(t Tok) returns Num
	return t.n
end 'rd'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(1) as Tok
	let u = Tok.create(2) as Tok
	keepLocal((t if lg(1) != 0 else u))
	_ = rd(t)
	_ = rd(u)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-ad-k-cond.maxon:27:9: use of moved value 't': its ownership moved to the result of a conditional or match
error E3102: specs/model-regions/model-hand-ad-k-cond.maxon:28:9: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ad-k-keeper-in-loop -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-keeper-in-loop` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function lg(x Num) returns Num
	return x
end 'lg'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(1) as Tok
	var i = 2 as Num
	while i != 0 'w1'
		keepLocal(t)
		i = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-keeper-in-for -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-keeper-in-for` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepLocal(t Tok)
end 'keepLocal'

function main() returns ExitCode
	let t = Tok.create(1) as Tok
	var xs = NumArray.create(0)
	xs.push(1)
	xs.push(2)
	for _ in xs 'f1'
		keepLocal(t)
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ad-k-param-keeper-twice -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `k-param-keeper-twice` of redteamAD.hand_ad3, in capmodel `reggio/REPORTRTAD.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tok is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tok'

function keepLocal(t Tok)
end 'keepLocal'

function two(consumes t Tok)
	keepLocal(t)
	keepLocal(t)
end 'two'

function main() returns ExitCode
	two(Tok.create(1))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-af-sh7-inner-let-iso-bx -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `sh7-inner-let-iso-bx` of redteamAF.hand_af16, in capmodel `reggio/REPORTRTAF.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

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
	let q = Bx.create(9) as Bx
	if lg(1) != 0 'i1'
		let q = Bx.create(3) as Bx
		takeB(q)
	end 'i1'
	takeB(q)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-m17-for-unique-array-copy -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `m17-for-unique-array-copy` of redteamAG.hand_ag10, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	var xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		let ignored1 = xs
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-ag-m17-for-unique-array-copy.maxon:18:18: use of moved value 'xs': it was moved in an earlier iteration of this loop
```

<!-- test: model-hand-ag-m18-for-unique-array-bare-read-call -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m18-for-unique-array-bare-read-call` of redteamAG.hand_ag10, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function len(xs TkArray) returns Num
	return 1
end 'len'

function main() returns ExitCode
	var xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for t in xs 'f1'
		if len(xs) < 0 then panic("unreachable")
	end 'f1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u18-nested-for-unique-array -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `u18-nested-for-unique-array` of redteamAG.hand_ag14, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	var xs = TkArray.create(0)
	xs.push(Tk.create(1))
	var last = 0 as Num
	for _ in xs 'f1'
		for t2 in xs 'f2'
			last = t2.n
		end 'f2'
	end 'f1'
	if last != 1 then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ag-u19-nested-for-unique-array-write -->
The compiler refuses it with E2013, where the earlier model refused it by `C-WRITE`, by the rule of docs/DIFFERENCES.md "`for` loops". Model program `u19-nested-for-unique-array-write` of redteamAG.hand_ag14, in capmodel `reggio/REPORTRTAG.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	let xs = TkArray.create(0)
	xs.push(Tk.create(1))
	for _ in xs 'f1'
		for t2 in xs 'f2'
			t2.n = 3
		end 'f2'
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-regions/model-hand-ag-u19-nested-for-unique-array-write.maxon:16:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-ag-u19-nested-for-unique-array-write.maxon:19:4: 'xs.get(..).n' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-ah-i3-fresh-into-param -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-fresh-into-param` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	let w = Bx.create(1)
	takeBx(w)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-fresh-in-loop-new-each -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-fresh-in-loop-new-each` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	var i = 2 as Num
	var j = 1 as Num
	while i != 0 'w1'
		let w = Bx.create(1)
		takeBx(w)
		i = j
		j = lg(0)
	end 'w1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-i3-fresh-then-reassigned-after-recovery -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `i3-fresh-then-reassigned-after-recovery` of redteamAH.hand_ah5, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	var w = Bx.create(1)
	takeBx(w)
	w = Bx.create(2)
	takeBx(w)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-fresh-var-loop-reset -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-fresh-var-loop-reset` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	var w = Bx.create(1)
	var i = 2 as Num
	var j = 1 as Num
	while i != 0 'w1'
		takeBx(w)
		w = Bx.create(2)
		i = j
		j = lg(0)
	end 'w1'
	takeBx(w)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-two-recoveries-one-statement -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-two-recoveries-one-statement` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	let a = Bx.create(1)
	let b = Bx.create(2)
	takeBx(a)
	takeBx(b)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-fresh-in-both-branches -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-fresh-in-both-branches` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	let a = Bx.create(1)
	if lg(1) != 0 'i1'
		takeBx(a)
	end 'i1' else 'e2'
		takeBx(a)
	end 'e2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ah-b-fresh-recover-in-one-branch -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `b-fresh-recover-in-one-branch` of redteamAH.hand_ah8, in capmodel `reggio/REPORTRTAH.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function lg(x Num) returns Num
	return x
end 'lg'

function takeBx(consumes b Bx)
end 'takeBx'

function main() returns ExitCode
	let a = Bx.create(1)
	if lg(1) != 0 'i1'
		takeBx(a)
	end 'i1'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ai-h2-no-try -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h2-no-try` of redteamAI.hand_ai7, in capmodel `reggio/REPORTRTAI.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx10
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx10'

function lg10(x Num) returns Num
	return x
end 'lg10'

function takeB10(consumes b Bx10)
end 'takeB10'

function soup()
	var w = Bx10.create(1)
	let a = w as Bx10
	takeB10(a)
	w = Bx10.create(lg10(2))
end 'soup'

function main() returns ExitCode
	soup()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-m-store-self -->
The compiler refuses it with E2013, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-store-self` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tm is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function put(h Km)
		h.k = self
	end 'put'
end 'Tm'

type Km
	var k as Tm

	static function create(k Tm) returns Self
		return Self{k: k}
	end 'create'
end 'Km'

function f(t Tm, h Km)
	let u = t
	u.put(h)
end 'f'

function main() returns ExitCode
	let h = Km.create(Tm.create(0))
	let t = Tm.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-regions/model-hand-aj-m-store-self.maxon:12:3: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-regions/model-hand-aj-m-store-self.maxon:12:9: 'self' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-regions/model-hand-aj-m-store-self.maxon:20:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-regions/model-hand-aj-m-store-self.maxon:25:10: 't' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: model-hand-aj-m-returns-self -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-returns-self` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tm is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function me() returns Tm
		return self
	end 'me'
end 'Tm'

type Km
	var k as Tm

	static function create(k Tm) returns Self
		return Self{k: k}
	end 'create'
end 'Km'

function f(t Tm, h Km)
	let u = t
	let w = u.me()
	h.k = w
end 'f'

function main() returns ExitCode
	let h = Km.create(Tm.create(0))
	let t = Tm.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-aj-m-returns-self.maxon:12:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-regions/model-hand-aj-m-returns-self.maxon:20:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-regions/model-hand-aj-m-returns-self.maxon:25:10: 't' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-m-returns-self.maxon:27:2: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: model-hand-aj-m-returns-self-direct -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m-returns-self-direct` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tm is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function me() returns Tm
		return self
	end 'me'
end 'Tm'

type Km
	var k as Tm

	static function create(k Tm) returns Self
		return Self{k: k}
	end 'create'
end 'Km'

function f(t Tm, h Km)
	let w = t.me()
	h.k = w
end 'f'

function main() returns ExitCode
	let h = Km.create(Tm.create(0))
	let t = Tm.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-aj-m-returns-self-direct.maxon:12:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: specs/model-regions/model-hand-aj-m-returns-self-direct.maxon:20:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tm' cannot be copied ('Tm' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-m-returns-self-direct.maxon:26:2: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: model-hand-aj-m-bump -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-bump` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tm is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function bump(mutates self)
		self.n = 2
	end 'bump'
end 'Tm'

type Km
	var k as Tm

	static function create(consumes k Tm) returns Self
		return Self{k: k}
	end 'create'
end 'Km'

function f(consumes t Tm, h Km)
	var u = t
	u.bump()
end 'f'

function main() returns ExitCode
	let h = Km.create(Tm.create(0))
	let t = Tm.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-aj-id-call -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `id-call` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function idTk(consumes x Tk) returns Tk
	return x
end 'idTk'

function f(consumes t Tk, mutates h Kp)
	let u = t
	let w = idTk(u)
	h.k = w
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-id-call.maxon:34:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-id-call-rename -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `id-call-rename` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function idTk(consumes x Tk) returns Tk
	return x
end 'idTk'

function f(consumes t Tk, mutates h Kp)
	let w = idTk(t)
	let u = w
	h.k = u
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-id-call-rename.maxon:34:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-pass2-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `pass2-store` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function pass2(consumes x Tk, h Kp) returns Tk
	let y = x
	return y
end 'pass2'

function f(consumes t Tk, mutates h Kp)
	let u = t
	h.k = pass2(u, h: h)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-pass2-store.maxon:34:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-keep2 -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `keep2` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function keepTk(consumes x Tk, mutates h Kp)
	h.k = x
end 'keepTk'

function keepTk2(consumes x Tk, mutates h Kp)
	let y = x
	keepTk(y, h: h)
end 'keepTk2'

function f(consumes t Tk, mutates h Kp)
	let u = t
	keepTk2(u, h: h)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-keep2.maxon:38:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-push -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `push` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function f(consumes t Tk, mutates a TkArray)
	let u = t
	a.push(u)
end 'f'

function main() returns ExitCode
	var a = TkArray.create(0)
	let t = Tk.create(1)
	f(t, a: a)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-push.maxon:23:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-record-literal-field -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `record-literal-field` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Tw2 is noncopyable
	var n as Num
	var t as Tk

	static function create(n Num, consumes t Tk) returns Self
		return Self{n: n, t: t}
	end 'create'
end 'Tw2'

type Kw2
	var w as Tw2

	static function create(consumes w Tw2) returns Self
		return Self{w: w}
	end 'create'
end 'Kw2'

function f(consumes tV Tk, mutates h Kw2)
	let u = tV
	h.w = Tw2.create(1, t: u)
end 'f'

function main() returns ExitCode
	var h = Kw2.create(Tw2.create(0, t: Tk.create(0)))
	let tV = Tk.create(1)
	f(tV, h: h)
	let ignored1 = tV.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-record-literal-field.maxon:38:17: use of moved value 'tV': its ownership moved to parameter 'tV'
```

<!-- test: model-hand-aj-cond-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `cond-store` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes t Tk, mutates h Kp)
	let u = t
	let w = Tk.create(0)
	h.k = (u if lg(1) != 0 else w)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-cond-store.maxon:34:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-cond-rename-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `cond-rename-store` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function lg(x Num) returns Num
	return x
end 'lg'

function f2(consumes t Tk, consumes t2 Tk, mutates h Kp)
	let u = (t if lg(1) != 0 else t2)
	h.k = u
end 'f2'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f2(t, t2: Tk.create(2), h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-cond-rename-store.maxon:33:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-loop-store-then-rename -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A let is a read-only place". Model program `loop-store-then-rename` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

function f(t Tk, h Kp)
	var u = Tk.create(0)
	var go = 1 as Num
	var once = 1 as Num
	while go != 0 'w1'
		h.k = u
		if once != 0 'i2'
			once = 0
			u = t
		end 'i2' else 'e3'
			u = Tk.create(5)
			go = 0
		end 'e3'
	end 'w1'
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
error E3900: specs/model-regions/model-hand-aj-loop-store-then-rename.maxon:16:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-loop-store-then-rename.maxon:25:3: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-regions/model-hand-aj-loop-store-then-rename.maxon:28:8: 't' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: model-hand-aj-loop-break -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A let is a read-only place". Model program `loop-break` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

function lg(x Num) returns Num
	return x
end 'lg'

function f(t Tk, h Kp)
	var u = Tk.create(0)
	var i = 0 as Num
	while lg(1) != 0 'w1'
		if i != 0 'i2'
			h.k = u
			break
		end 'i2'
		u = t
		i = 1
	end 'w1'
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
error E3900: specs/model-regions/model-hand-aj-loop-break.maxon:16:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-loop-break.maxon:29:4: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-regions/model-hand-aj-loop-break.maxon:32:7: 't' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: model-hand-aj-loop-for -->
The compiler refuses it with E3900, where the earlier model refused it by `E3102`, by the rule of docs/DIFFERENCES.md "A let is a read-only place". Model program `loop-for` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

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

function f(t Tk, h Kp, xs NumArray)
	var u = Tk.create(0)
	for _ in xs 'f1'
		h.k = u
		u = t
	end 'f1'
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	let xs = NumArray.create(0)
	xs.push(1)
	xs.push(2)
	f(t, h: h, xs: xs)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-aj-loop-for.maxon:18:18: 'k' is borrowed, not owned, so it cannot be moved into field 'k'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-loop-for.maxon:25:3: 'h.k' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: specs/model-regions/model-hand-aj-loop-for.maxon:26:7: 't' is borrowed, not owned, so it cannot be moved into variable 'u'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-aj-loop-for.maxon:34:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-aj-loop-for.maxon:35:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-aj-recursion -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `recursion` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function lg(x Num) returns Num
	return x
end 'lg'

function r1(consumes t Tk, mutates h Kp, nV Num)
	let u = t
	if nV != 0 'i1'
		r1(u, h: h, nV: lg(0))
	end 'i1' else 'e2'
		h.k = u
	end 'e2'
end 'r1'

function f(consumes t Tk, mutates h Kp)
	r1(t, h: h, nV: 2)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-recursion.maxon:41:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-mutual -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `mutual` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function lg(x Num) returns Num
	return x
end 'lg'

function ra(consumes t Tk, mutates h Kp, nV Num)
	let u = t
	if nV != 0 'i1'
		rb(u, h: h, nV: lg(0))
	end 'i1' else 'e2'
		rb(u, h: h, nV: lg(0))
	end 'e2'
end 'ra'

function rb(consumes t Tk, mutates h Kp, nV Num)
	let w = t
	if nV != 0 'i1'
		ra(w, h: h, nV: lg(0))
	end 'i1' else 'e2'
		h.k = w
	end 'e2'
end 'rb'

function f(consumes t Tk, mutates h Kp)
	ra(t, h: h, nV: 3)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-mutual.maxon:50:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-fits-local-two-vars -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `fits-local-two-vars` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, mutates h Kp)
	var a = Tk.create(0)
	var b = Tk.create(0)
	a = t
	b = a
	h.k = b
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-fits-local-two-vars.maxon:32:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-lend-then-keep-alias -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `lend-then-keep-alias` of redteamAJ.hand_aj3, in capmodel `reggio/REPORTRTAJ.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function idTk(consumes x Tk) returns Tk
	return x
end 'idTk'

function f(consumes t Tk, mutates h Kp)
	let u = t
	h.k = idTk(u)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-aj-lend-then-keep-alias.maxon:33:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-aj-ovo-loop-window -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `ovo-loop-window` of redteamAJ.hand_aj5, in capmodel `reggio/REPORTRTAJ.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function sc(xs NumArray)
	var b = Bx.create(1)
	for x in xs 'f1'
		b = Bx.create(x)
	end 'f1'
	b.n = 2
end 'sc'

function main() returns ExitCode
	var xs = NumArray.create(0)
	xs.push(1)
	sc(xs)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-al-k-value-cond -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-value-cond` of redteamAL/hand_al2.txt, in capmodel `reggio/REPORTRTAL.txt`.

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
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep, n: n}
	end 'create'
end 'Ko'

function n(t Tq) returns Num
	return t.b.n
end 'n'

function main() returns ExitCode
	let q = Tq.create(1, b: Bx.create(2))
	let z = n((q if 1 != 0 else q))
	q.b.n = z
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-al-k-value-cond.maxon:17:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-al-k-value-cond.maxon:30:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: specs/model-regions/model-hand-al-k-value-cond.maxon:41:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-al-ca-let-cond-alias -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ca-let-cond-alias` of redteamAL/hand_al3.txt, in capmodel `reggio/REPORTRTAL.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'
end 'Tq'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	var q2 = (q if 1 != 0 else q)
	q2.n = 5
	q.n = 6
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-al-ca-let-cond-alias.maxon:25:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-al-ca-push-cond -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `ca-push-cond` of redteamAL/hand_al3.txt, in capmodel `reggio/REPORTRTAL.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'
end 'Tq'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	var xs = TqArray.create(0)
	xs.push((q if 1 != 0 else q))
	q.n = 6
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-al-ca-push-cond.maxon:27:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-al-ca-lend-cond-write-other -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `ca-lend-cond-write-other` of redteamAL/hand_al3.txt, in capmodel `reggio/REPORTRTAL.txt`.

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
end 'Tq'

function rdQ(t Tq) returns Num
	return t.n
end 'rdQ'

function wrT(t Tq)
	t.n = 7
end 'wrT'

function main() returns ExitCode
	let q = Tq.create(1, b: Bx.create(2))
	let q2 = Tq.create(1, b: Bx.create(2))
	_ = rdQ((q if 1 != 0 else q2))
	wrT(q)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-al-ca-lend-cond-write-other.maxon:17:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-regions/model-hand-al-ca-lend-cond-write-other.maxon:26:2: 't.n' cannot be changed because 't' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3064: specs/model-regions/model-hand-al-ca-lend-cond-write-other.maxon:32:2: result of pure function 'rdQ' must be used
error E3102: specs/model-regions/model-hand-al-ca-lend-cond-write-other.maxon:33:6: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-al-nl-for-for-same -->
The compiler refuses it with E3900, where the earlier model refused it by `C-WRITE`, by the rule of docs/DIFFERENCES.md "`for` loops". Model program `nl-for-for-same` of redteamAL/hand_al3.txt, in capmodel `reggio/REPORTRTAL.txt`.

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

function rdQ(t Tq) returns Num
	return t.n
end 'rdQ'

function main() returns ExitCode
	let xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for a in xs 'f1'
		for bV in xs 'f2'
			a.n = rdQ(bV)
			bV.n = 2
		end 'f2'
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-al-nl-for-for-same.maxon:19:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-regions/model-hand-al-nl-for-for-same.maxon:29:2: 'xs' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-al-nl-for-for-same.maxon:32:4: 'xs.get(..).n' cannot be changed because 'xs' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-al-nl-for-for-same.maxon:33:4: 'xs.get(..).n' cannot be changed because 'xs' is a let; declare it with 'var'
```

<!-- test: model-hand-al-nl-for-for-read -->
The compiler refuses it with E3186, where the model (`core-m3w-fa25`) accepts it, by the rule of docs/LANGUAGE_REFERENCE.md "Exclusivity: No Two Names Reach One Place": the variable of the outer `for mutates` is an element of `xs`, two elements of one collection always overlap, and the inner `for` holds the elements it lends while its body runs. Model program `nl-for-for-read` of redteamAL/hand_al3.txt, in capmodel `reggio/REPORTRTAL.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'
end 'Tq'

function rdQ(t Tq) returns Num
	return t.n
end 'rdQ'

function main() returns ExitCode
	var xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	for mutates a in xs 'f1'
		for bV in xs 'f2'
			a.n = rdQ(bV)
		end 'f2'
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/model-regions/model-hand-al-nl-for-for-read.maxon:32:4: 'xs.get(..).n' is borrowed by the enclosing loop over 'xs', which lends its elements while the body runs; 'Array with Tq' cannot be copied ('Array with Tq' holds 'Tq' as its elements; 'Tq' is declared 'is noncopyable'), so change it after the loop
```

<!-- test: model-hand-al-nl-for-then-for-mutates -->
The program of `model-hand-al-nl-for-for-read` with its inner loop ended before the elements change: it keeps what the loop read in a variable, and the change comes after.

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
		return Self{n: n, b: b.clone()}
	end 'create'
end 'Tq'

function rdQ(t Tq) returns Num
	return t.n
end 'rdQ'

function main() returns ExitCode
	var xs = TqArray.create(0)
	xs.push(Tq.create(1, b: Bx.create(2)))
	var read = 0 as Num
	for bV in xs 'f1'
		read = rdQ(bV)
	end 'f1'
	for mutates a in xs 'f2'
		a.n = read
	end 'f2'
	print("{xs.count()} {read}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: model-hand-am-cl-array-closed -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `cl-array-closed` of redteamAM/hand_am3.txt, in capmodel `reggio/REPORTRTAM.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TcArray = Array with Tc

type Tc is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tc'

function pa(xs TcArray) returns Num
	return 1
end 'pa'

function main() returns ExitCode
	var xs = TcArray.create(0)
	xs.push(Tc.create(1))
	if pa(xs) < 0 then panic("unreachable")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ao-f2-onecall-open-cond-path -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `f2-onecall-open-cond-path` of redteamAO/hand_ao1.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Hi is noncopyable
	var b as Bx

	static function create(consumes b Bx) returns Self
		return Self{b: b}
	end 'create'
end 'Hi'

function wr(mutates x Bx)
	x.n = 5
end 'wr'

function main() returns ExitCode
	let h = Hi.create(Bx.create(1))
	let g = Hi.create(Bx.create(2))
	var bx = (h if 1 != 0 else g).b.clone()
	wr(bx)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-ao-o1-onecall-open-cond-field-plus-holder -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o1-onecall-open-cond-field-plus-holder` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(a Tk, b Ht)
	b.t = Tk.create(9)
	a.n = 3
end 'two'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	two((h if 1 != 0 else g).t, b: h)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o1-onecall-open-cond-field-plus-holder.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o1-onecall-open-cond-field-plus-holder.maxon:21:2: 'b.t' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o1-onecall-open-cond-field-plus-holder.maxon:22:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3102: specs/model-regions/model-hand-ao-o1-onecall-open-cond-field-plus-holder.maxon:28:33: use of moved value 'h': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ao-o1c-onecall-open-field-plus-holder-control -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o1c-onecall-open-field-plus-holder-control` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(a Tk, b Ht)
	b.t = Tk.create(9)
	a.n = 3
end 'two'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	_ = Ht.create(Tk.create(2))
	two(h.t, b: h)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o1c-onecall-open-field-plus-holder-control.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o1c-onecall-open-field-plus-holder-control.maxon:21:2: 'b.t' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o1c-onecall-open-field-plus-holder-control.maxon:22:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: model-hand-ao-o1e-onecall-open-cond-field-else-arm -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o1e-onecall-open-cond-field-else-arm` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(a Tk, b Ht)
	b.t = Tk.create(9)
	a.n = 3
end 'two'

function lg(x Num) returns Num
	return x
end 'lg'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	two((h if lg(0) != 0 else g).t, b: g)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o1e-onecall-open-cond-field-else-arm.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o1e-onecall-open-cond-field-else-arm.maxon:21:2: 'b.t' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o1e-onecall-open-cond-field-else-arm.maxon:22:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3102: specs/model-regions/model-hand-ao-o1e-onecall-open-cond-field-else-arm.maxon:32:37: use of moved value 'g': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ao-o1r-onecall-open-cond-field-holder-first -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o1r-onecall-open-cond-field-holder-first` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(b Ht, a Tk)
	b.t = Tk.create(9)
	a.n = 3
end 'two'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	two(h, a: (h if 1 != 0 else g).t)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o1r-onecall-open-cond-field-holder-first.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o1r-onecall-open-cond-field-holder-first.maxon:21:2: 'b.t' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o1r-onecall-open-cond-field-holder-first.maxon:22:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3102: specs/model-regions/model-hand-ao-o1r-onecall-open-cond-field-holder-first.maxon:28:13: 'h' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
```

<!-- test: model-hand-ao-o6-two-opens-same-cond-slot -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o6-two-opens-same-cond-slot` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(a Tk, b Tk)
	a.n = 3
	b.n = 4
end 'two'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	two((h if 1 != 0 else g).t, b: (h if 1 != 0 else g).t)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o6-two-opens-same-cond-slot.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o6-two-opens-same-cond-slot.maxon:21:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o6-two-opens-same-cond-slot.maxon:22:2: 'b.n' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3102: specs/model-regions/model-hand-ao-o6-two-opens-same-cond-slot.maxon:28:34: use of moved value 'h': its ownership moved to the result of a conditional or match
error E3102: specs/model-regions/model-hand-ao-o6-two-opens-same-cond-slot.maxon:28:51: use of moved value 'g': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ao-o6c-two-opens-same-slot-control -->
The model (`core-m3w-fa25`) refuses it by `C-ONECALL`; the compiler refuses it with E3102. The model reports the first rule that fails and the compiler every independent error, so the codes differ. Model program `o6c-two-opens-same-slot-control` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(consumes t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(mutates a Tk, mutates b Tk)
	a.n = 3
	b.n = 4
end 'two'

function main() returns ExitCode
	var h = Ht.create(Tk.create(1))
	if Ht.create(Tk.create(2)).t.n < 0 then panic("unreachable")
	two(h.t, b: h.t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-ao-o6c-two-opens-same-slot-control.maxon:28:16: 'h.t' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
```

<!-- test: model-hand-ao-o6m-open-cond-slot-plus-path-slot -->
The compiler refuses it with E3900, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `o6m-open-cond-slot-plus-path-slot` of redteamAO/hand_ao2.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function two(a Tk, b Tk)
	a.n = 3
	b.n = 4
end 'two'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	two((h if 1 != 0 else g).t, b: h.t)
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-ao-o6m-open-cond-slot-plus-path-slot.maxon:16:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-ao-o6m-open-cond-slot-plus-path-slot.maxon:21:2: 'a.n' cannot be changed because 'a' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-o6m-open-cond-slot-plus-path-slot.maxon:22:2: 'b.n' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3102: specs/model-regions/model-hand-ao-o6m-open-cond-slot-plus-path-slot.maxon:28:33: use of moved value 'h': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-ao-m4-method-receiver-cond-field -->
The compiler refuses it with E2013, where the earlier model refused it by `C-ONECALL`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `m4-method-receiver-cond-field` of redteamAO/hand_ao3.txt, in capmodel `reggio/REPORTRTAO.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function bump(h Ht)
		h.t = Tk.create(7)
		self.n = 3
	end 'bump'
end 'Tk'

type Ht is noncopyable
	var t as Tk

	static function create(t Tk) returns Self
		return Self{t: t}
	end 'create'
end 'Ht'

function main() returns ExitCode
	let h = Ht.create(Tk.create(1))
	let g = Ht.create(Tk.create(2))
	(h if 1 != 0 else g).t.bump(g)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/model-regions/model-hand-ao-m4-method-receiver-cond-field.maxon:12:3: 'h.t' cannot be changed because 'h' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/model-regions/model-hand-ao-m4-method-receiver-cond-field.maxon:13:8: 'self.n' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
error E3900: specs/model-regions/model-hand-ao-m4-method-receiver-cond-field.maxon:21:18: 't' is borrowed, not owned, so it cannot be moved into field 't'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3102: specs/model-regions/model-hand-ao-m4-method-receiver-cond-field.maxon:28:30: use of moved value 'g': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa15-h2-no-try -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `h2-no-try` of redteamFA15.hand_fa15d, in capmodel `reggio/REPORTFA15.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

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

function soup()
	var w = Bx.create(1)
	let a = w as Bx
	takeB(a)
	w = Bx.create(lg(2))
end 'soup'

function main() returns ExitCode
	soup()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-let-dies -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-let-dies` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp)
	var u = t
	u.n = 3
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-var-overwritten -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-var-overwritten` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp)
	var u = t
	u.n = 3
	u = Tk.create(2)
	u.n = 4
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-chain -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-chain` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp)
	let u = t
	let w = u
	var x = w
	x.n = 1
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-assign -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-assign` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp)
	var u = Tk.create(0)
	u = t
	u.n = 1
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-lent-on -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-lent-on` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function rdTk(x Tk)
end 'rdTk'

function f(consumes t Tk, h Kp)
	let u = t
	rdTk(u)
	rdTk(u)
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-in-branch -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-in-branch` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function lg(x Num) returns Num
	return x
end 'lg'

function f(consumes t Tk, h Kp)
	if lg(1) != 0 'i1'
		var u = t
		u.n = 2
	end 'i1'
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-method -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-method` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Mm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function g(consumes t Tk)
		var u = t
		u.n = 2
	end 'g'
end 'Mm'

function main() returns ExitCode
	let m = Mm.create(0)
	let t = Tk.create(1)
	m.g(t)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-slot-lend -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `r-slot-lend` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function fs(consumes t Tk)
	var u = t
	u.n = 3
end 'fs'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	fs(h.k)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa17-r-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, mutates h Kp)
	let u = t
	h.k = u
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-store.maxon:29:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-chain-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-chain-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, mutates h Kp)
	let u = t
	let w = u
	h.k = w
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-chain-store.maxon:30:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-assign-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-assign-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, mutates h Kp)
	var u = Tk.create(0)
	u = t
	h.k = u
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-assign-store.maxon:30:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-var2-assign-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-var2-assign-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f2(consumes t Tk, consumes t2 Tk, mutates h Kp)
	var u = t2
	u = t
	h.k = u
end 'f2'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f2(t, t2: Tk.create(2), h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-var2-assign-store.maxon:30:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-return -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-return` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp) returns Tk
	let u = t
	return u
end 'f'

function main() returns ExitCode
	let h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	if f(t, h: h).n < 0 then panic("unreachable")
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-return.maxon:29:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-record-literal -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-record-literal` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function f(consumes t Tk, h Kp)
	let u = t
	if Kp.create(u).k.n < 0 then panic("unreachable")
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
error E3102: specs/model-regions/model-hand-fa17-r-record-literal.maxon:29:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-keeping-callee -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-keeping-callee` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function keepTk(consumes x Tk, mutates h Kp)
	h.k = x
end 'keepTk'

function f(consumes t Tk, mutates h Kp)
	let u = t
	keepTk(u, h: h)
end 'f'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	f(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-keeping-callee.maxon:33:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-r-method-store -->
The model (`core-m3w-fa25`) refuses it by `E3102`; the compiler refuses it with E3102. Model program `r-method-store` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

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

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

type Mm
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function g(consumes t Tk, mutates h Kp)
		let u = t
		h.k = u
	end 'g'
end 'Mm'

function main() returns ExitCode
	let m = Mm.create(0)
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	m.g(t, h: h)
	let ignored1 = t.n
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/model-regions/model-hand-fa17-r-method-store.maxon:38:17: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: model-hand-fa17-m-plain-mutable -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `m-plain-mutable` of redteamFA17.hand_fa17a, in capmodel `reggio/REPORTFA17.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function g(mutates b Bx)
	b.n = 3
end 'g'

function main() returns ExitCode
	var b = Bx.create(1)
	g(b)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa19-x-direct-lent-plain-value-control -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `x-direct-lent-plain-value-control` of redteamFA19.hand_fa19, in capmodel `reggio/REPORTFA19.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'
end 'Tq'

function n(t Tq) returns Num
	return t.b.n
end 'n'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	let z = n(q)
	q.b.n = z
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa20-p2-value-result -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `p2-value-result` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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

function size(t Tq) returns Num
	return t.n
end 'size'

function main() returns ExitCode
	let q = Tq.create(1, b: Bx.create(2))
	let q2 = Tq.create(1, b: Bx.create(2))
	_ = Tq.create(1, b: Bx.create(2))
	let r = size((q if 1 != 0 else q2))
	q.n = r
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-fa20-p2-value-result.maxon:17:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa20-p2-value-result.maxon:25:15: 'self.b' is borrowed, not owned, so it cannot be moved into the return value; use 'self.b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa20-p2-value-result.maxon:34:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: specs/model-regions/model-hand-fa20-p2-value-result.maxon:47:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa20-p2-not-isolated -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `p2-not-isolated` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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

function part(t Tq) returns Bx
	return t.b
end 'part'

function main() returns ExitCode
	let q = Tq.create(1, b: Bx.create(2))
	let q2 = Tq.create(1, b: Bx.create(2))
	_ = Tq.create(1, b: Bx.create(2))
	let r = part((q if 1 != 0 else q2))
	r.n = 4
	q.n = 3
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:17:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:25:15: 'self.b' is borrowed, not owned, so it cannot be moved into the return value; use 'self.b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:34:21: 'keep' is borrowed, not owned, so it cannot be moved into field 'keep'; use 'keep.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:39:11: 't.b' is borrowed, not owned, so it cannot be moved into the return value; use 't.b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:47:2: 'r.n' cannot be changed because 'r' is a let; declare it with 'var'
error E3102: specs/model-regions/model-hand-fa20-p2-not-isolated.maxon:48:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: model-hand-fa20-p3-kept-not-isolated -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p3-kept-not-isolated` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b.clone()
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

type Wq is noncopyable
	var q as Tq

	static function create(consumes q Tq) returns Self
		return Self{q: q}
	end 'create'
end 'Wq'

function keepW(consumes t Tq) returns Wq
	return Wq.create(t)
end 'keepW'

function main() returns ExitCode
	let qV = Tq.create(1, b: Bx.create(2))
	var w = keepW(qV)
	w.q.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa20-p4-read-part -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-read-part` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b.clone()
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

function rdPart(t Tq) returns Num
	let x = t.b.clone()
	return x.n
end 'rdPart'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	let r = rdPart(q)
	q.n = r
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa20-p4-return-part -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-return-part` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b.clone()
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

function part(t Tq) returns Bx
	return t.b.clone()
end 'part'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	if part(q).n < 0 then panic("unreachable")
	q.n = 3
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa20-p4-store-part -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-store-part` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b.clone()
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

function stPart(t Tq, mutates o Ko)
	o.keep = t.b.clone()
end 'stPart'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	var o = Ko.create(Bx.create(0), n: 0)
	stPart(q, o: o)
	q.n = 3
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa20-p4-lent-twice-read -->
The model (`core-m3w-fa25`) accepts it and its oracle runs it clean; the compiler accepts it and the program exits 0. Model program `p4-lent-twice-read` of redteamFA20.hand_fa20, in capmodel `reggio/REPORTFA20.txt`.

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
		return Self{n: n, b: b.clone()}
	end 'create'

	function mkK() returns Ko
		return Ko.create(self.b, n: 1)
	end 'mkK'

	function part() returns Bx
		return self.b.clone()
	end 'part'
end 'Tq'

type Ko
	var keep as Bx
	var n as Num

	static function create(keep Bx, n Num) returns Self
		return Self{keep: keep.clone(), n: n}
	end 'create'
end 'Ko'

function part(t Tq) returns Bx
	return t.b.clone()
end 'part'

function rdPart(t Tq) returns Num
	let x = t.b.clone()
	return x.n
end 'rdPart'

function main() returns ExitCode
	var q = Tq.create(1, b: Bx.create(2))
	let a = rdPart(q)
	q.n = a
	if part(q).n < 0 then panic("unreachable")
	q.n = 4
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: model-hand-fa22-k-for-field-container-write -->
The compiler refuses it with E3900, where the earlier model refused it by `C-WRITE`, by the rule of docs/DIFFERENCES.md "A value has one owner". Model program `k-for-field-container-write` of redteamFA22.hand_fa22, in capmodel `reggio/REPORTFA22.txt`.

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

type Ha is noncopyable
	var xs as TqArray
	var n as Num

	static function create(xs TqArray, n Num) returns Self
		return Self{xs: xs, n: n}
	end 'create'
end 'Ha'

function main() returns ExitCode
	let h = Ha.create(TqArray.create(0), n: 0)
	h.xs.push(Tq.create(1, b: Bx.create(2)))
	for t in h.xs 'f1'
		h.n = 5
		t.n = 2
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-fa22-k-for-field-container-write.maxon:19:24: 'b' is borrowed, not owned, so it cannot be moved into field 'b'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/model-regions/model-hand-fa22-k-for-field-container-write.maxon:28:19: 'xs' is borrowed, not owned, so it cannot be moved into field 'xs'; 'Array with Tq' cannot be copied ('Array with Tq' holds 'Tq' as its elements; 'Tq' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-fa22-k-for-field-container-write.maxon:34:4: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-fa22-k-for-field-container-write.maxon:36:3: 'h.n' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-fa22-k-for-field-container-write.maxon:37:3: 'h.xs.get(..).n' cannot be changed because 'h' is a let; declare it with 'var'
```

<!-- test: model-hand-fa24-a1-for-cond-path-elem-write -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a1-for-cond-path-elem-write` of redteamFA24/hand_fa24.txt, in capmodel `reggio/REPORTFA24.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ha is noncopyable
	var xs as TkArray

	static function create(xs TkArray) returns Self
		return Self{xs: xs}
	end 'create'
end 'Ha'

function main() returns ExitCode
	let h = Ha.create(TkArray.create(0))
	let g = Ha.create(TkArray.create(0))
	h.xs.push(Tk.create(1))
	for e in (h if 1 != 0 else g).xs 'f1'
		e.n = 2
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-fa24-a1-for-cond-path-elem-write.maxon:18:19: 'xs' is borrowed, not owned, so it cannot be moved into field 'xs'; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-fa24-a1-for-cond-path-elem-write.maxon:25:4: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-fa24-a1-for-cond-path-elem-write.maxon:27:3: 'e.n' is a part of 'e', the variable of a plain for, which lends each element read-only, and 'for mutates' walks only an Array place the function may change; change the collection through its own methods
```

<!-- test: model-hand-fa24-a3-for-cond-locals-unrelated-write -->
The compiler refuses it with E3900, where the earlier model accepted it, by the rule of docs/DIFFERENCES.md "A `let` is a read-only place". Model program `a3-for-cond-locals-unrelated-write` of redteamFA24/hand_fa24.txt, in capmodel `reggio/REPORTFA24.txt`.

```maxon
typealias Num = int(i64.min to i64.max)

typealias TkArray = Array with Tk

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Ha is noncopyable
	var xs as TkArray
	var c as Num

	static function create(xs TkArray, c Num) returns Self
		return Self{xs: xs, c: c}
	end 'create'
end 'Ha'

function main() returns ExitCode
	let h = Ha.create(TkArray.create(0), c: 0)
	let g = Ha.create(TkArray.create(0), c: 0)
	let o = Ha.create(TkArray.create(0), c: 0)
	h.xs.push(Tk.create(1))
	for e in (h if 1 != 0 else g).xs 'f1'
		o.c = 5
		e.n = 2
	end 'f1'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/model-regions/model-hand-fa24-a3-for-cond-locals-unrelated-write.maxon:19:19: 'xs' is borrowed, not owned, so it cannot be moved into field 'xs'; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
error E2013: specs/model-regions/model-hand-fa24-a3-for-cond-locals-unrelated-write.maxon:27:4: 'h.xs' cannot be changed because 'h' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-fa24-a3-for-cond-locals-unrelated-write.maxon:29:3: 'o.c' cannot be changed because 'o' is a let; declare it with 'var'
error E2013: specs/model-regions/model-hand-fa24-a3-for-cond-locals-unrelated-write.maxon:30:3: 'e.n' is a part of 'e', the variable of a plain for, which lends each element read-only, and 'for mutates' walks only an Array place the function may change; change the collection through its own methods
```
