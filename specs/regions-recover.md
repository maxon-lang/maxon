---
feature: regions-recover
status: experimental
keywords: [move, fresh, consumes, payload, match, freeze, send, part, cycle, E3102, E3900, E4014]
category: semantics
---

# A local, a payload or a part that moves goes whole, and is not named again

## Documentation

A local initialised from a fresh value (`let fresh = Box.create(3)`) moves the first time it is passed to a `consumes`
parameter, stored or frozen. A read before that only lends it, so the move hands over the whole value. A read after the
move is E3102, whether it is in the next lap of a loop or through a second name that took the value.

A `match consumes` over a union that holds a value with a destructor takes the union apart: the payload with a destructor
ends, and a plain payload moves into a field of a local or of a service, or into `freeze`.

A part moved out of a record (`h.k = t.b`) leaves the record without it, so the record cannot be sent in a message, passed
to a function that sends it, given to `spawn` or returned as a reply (E3102). A record whose parts all stay in it crosses
whole, and so does a value whose type holds itself through an array. A type that holds itself through a union payload is
refused at its declaration (E4014), whichever of the two types comes first.

A callee that is only lent a value cannot keep it, or a part of it, in what it returns (E3900): it takes the value
`consumes`, which moves it from the caller. A callee that only lends leaves the value the caller's to write.

## Tests

<!-- test: a-fresh-local-moves-into-an-isolated-parameter-on-its-first-read -->
`fresh` is read once, as the argument of an `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(3)
	consume(fresh)
	return 0
end 'main'
```
```stdout
consumed 3
```
```exitcode
0
```

<!-- test: a-fresh-local-is-declared-isolated-from-its-first-read -->
`fresh` becomes the `isolated` local `kept`.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(4)
	let kept = fresh as Box
	consume(kept)
	return 0
end 'main'
```
```stdout
consumed 4
```
```exitcode
0
```

<!-- test: a-fresh-local-inside-an-isolated-initializer-moves-with-it -->
The union literal that holds `fresh` is the initializer of an `isolated` local, so `fresh` is read once, inside it.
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
	holding(box Box)
end 'Slot'

function drain(consumes s Slot)
	match s 'which'
		empty then print("empty\n")
		holding then print("holding\n")
	end 'which'
end 'drain'

function main() returns ExitCode
	let fresh = Box.create(5)
	let slot = Slot.holding(fresh) as Slot
	drain(slot)
	return 0
end 'main'
```
```stdout
holding
```
```exitcode
0
```

<!-- test: a-fresh-local-is-frozen-and-merged-on-its-first-read -->
The first read of `fresh` is the operand of `freeze`.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let fresh = Box.create(6)
	let frozen = freeze(fresh)
	print("frozen {frozen.n}\n")
	return 0
end 'main'
```
```stdout
frozen 6
```
```exitcode
0
```

<!-- test: a-local-read-before-it-moves-into-a-consumes-parameter-is-moved-whole -->
The `print` reads `fresh`, and `consume` then takes the whole value: the read only lends it, so the move that follows hands over a value nothing else names, and `consume` prints the 3 that `main` printed.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(3)
	print("{fresh.n}\n")
	consume(fresh)
	return 0
end 'main'
```
```stdout
3
consumed 3
```
```exitcode
0
```

<!-- test: a-fresh-local-is-moved-once-it-is-recovered -->
`consume(fresh)` moved `fresh`, so the next read is a use after the move.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(3)
	consume(fresh)
	consume(fresh)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-recover/a-fresh-local-is-moved-once-it-is-recovered.maxon:19:10: use of moved value 'fresh': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-moved-by-a-loop-body-is-moved-again-on-the-next-lap -->
`consume` takes `fresh` whole on the first lap, so the second lap would hand over a value that is already gone.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(3)
	var lap = 0 as Count
	while lap < 2 'laps'
		consume(fresh)
		lap = lap + 1
	end 'laps'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:20:11: use of moved value 'fresh': it was moved in an earlier iteration of this loop; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-moved-into-a-second-name-is-not-moved-again -->
`alias` takes `fresh` whole, so handing `fresh` to `consume` afterwards moves a value that is already gone.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let fresh = Box.create(3)
	let alias = fresh
	consume(fresh)
	print("{alias.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:10: use of moved value 'fresh': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-each-match-arm-leaves-fresh-is-fresh-after-the-match -->
One arm gives `fresh` a new `Box` and the other leaves the one it was declared with; neither reads it, so it is fresh after the `match` and moves into the `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum Side
	left
	right
end 'Side'

function side() returns Side
	return Side.left
end 'side'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	var fresh = Box.create(1)
	match side() 'which'
		left then fresh = Box.create(2)
		right then print("right\n")
	end 'which'
	consume(fresh)
	return 0
end 'main'
```
```stdout
consumed 2
```
```exitcode
0
```

<!-- test: a-local-one-match-arm-assigns-and-the-other-reads-is-moved-whole-after-the-match -->
The `left` arm assigns `fresh` and the `right` arm reads it; after the `match`, `consume` takes whichever value `fresh` holds, here the one `left` assigned.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum Side
	left
	right
end 'Side'

function side() returns Side
	return Side.left
end 'side'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	var fresh = Box.create(1)
	match side() 'which'
		left then fresh = Box.create(2)
		right then print("right {fresh.n}\n")
	end 'which'
	consume(fresh)
	return 0
end 'main'
```
```stdout
consumed 2
```
```exitcode
0
```

<!-- test: a-local-assigned-a-try-of-a-fresh-call-with-a-fresh-fallback-is-fresh -->
`fresh` is moved, then given either `build`'s new `Box` or the fallback's, so it is fresh again and moves into the `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum BuildError implements Error
	refused
end 'BuildError'

function build(n Count) returns Box throws BuildError
	if n == 0 'refuse'
		throw BuildError.refused
	end 'refuse'
	return Box.create(n)
end 'build'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	var fresh = Box.create(1)
	consume(fresh)
	fresh = try build(0) otherwise Box.create(3)
	consume(fresh)
	return 0
end 'main'
```
```stdout
consumed 1
consumed 3
```
```exitcode
0
```

<!-- test: the-plain-payload-of-an-owned-union-goes-where-an-isolated-value-does -->
`u` is an `isolated` local holding a linear union, and the `match` consumes it. `y` is the lone plain payload of its case, so it is recovered into `consume`'s `isolated` parameter.
```maxon
typealias Count = int(0 to 1000)

type Pad
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self)
		print("fin {self.n}\n")
	end 'fin'
end 'Pad'

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Parcel
	pad(p Pad)
	box(b Box)
end 'Parcel'

function consume(consumes b Box)
	print("consumed {b.n}\n")
end 'consume'

function main() returns ExitCode
	let parcel = Parcel.box(Box.create(7)) as Parcel
	match consumes parcel 'unpack'
		pad(p) then p.fin()
		box(b) then consume(b.clone())
	end 'unpack'
	return 0
end 'main'
```
```stdout
consumed 7
```
```exitcode
0
```

<!-- test: a-payload-of-a-consumed-parcel-moves-into-a-field-of-a-local -->
The service's `load` matches its consumed `Parcel`: the `pad` payload ends, and the plain `box` payload moves into the `label` field of a local `shelf`, which then prints it.
```maxon
typealias Count = int(0 to 1000)

type Pad
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self)
		print("fin {self.n}\n")
	end 'fin'
end 'Pad'

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	var label as Box

	static function create(consumes label Box) returns Self
		return Self{label: label}
	end 'create'
end 'Shelf'

union Parcel
	pad(p Pad)
	box(b Box)
end 'Parcel'

function settle(consumes p Parcel)
	match consumes p 'which'
		pad(x) then x.fin()
		box then print("box\n")
	end 'which'
end 'settle'

service Bay
	var loads as Count

	static function create() returns Self
		return Self{loads: 0}
	end 'create'

	export function load(mutates self, consumes p Parcel)
		self.loads = 1
		var shelf = Shelf.create(Box.create(0))

		match consumes p 'unpack'
			pad(x) then x.fin()
			box(b) then shelf.label = b
		end 'unpack'

		print("label {shelf.label.n}\n")
	end 'load'
end 'Bay'

function main() returns ExitCode
	let bay = spawn Bay.create()

	try bay.load(Parcel.box(Box.create(8))) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then settle(back)
			cancelled(back) then settle(back)
		end 'why'
	end 'refused'

	bay.handle.shutdown()
	bay.wait()
	return 0
end 'main'
```
```stdout
label 8
```
```exitcode
0
```

<!-- test: the-plain-payload-of-a-consumed-union-is-frozen-by-its-arm -->
`match consumes` takes the plain payload `b` out of `parcel`, and its arm freezes it; the program prints nothing.
```maxon
typealias Count = int(0 to 1000)

type Pad
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self)
		print("fin {self.n}\n")
	end 'fin'
end 'Pad'

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Parcel
	pad(p Pad)
	box(b Box)
end 'Parcel'

function main() returns ExitCode
	let parcel = Parcel.box(Box.create(9)) as Parcel

	match consumes parcel 'unpack'
		pad(p) then p.fin()
		box(b) then _ = freeze(b)
	end 'unpack'

	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-behaviour-stores-the-plain-payload-of-its-message-in-an-isolated-slot -->
The behaviour owns its `isolated` message parameter `p`, matches it, and stores the payload in the `isolated` field `item`.
```maxon
typealias Count = int(0 to 1000)

type Pad
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self)
		print("fin {self.n}\n")
	end 'fin'
end 'Pad'

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Parcel
	pad(p Pad)
	box(b Box)
end 'Parcel'

function settle(consumes p Parcel)
	match consumes p 'which'
		pad(x) then x.fin()
		box then print("box\n")
	end 'which'
end 'settle'

service Shed
	var item as Box

	static function create(consumes item Box) returns Self
		return Self{item: item}
	end 'create'

	export function store(mutates self, consumes p Parcel)
		match consumes p 'unpack'
			pad(x) then x.fin()
			box(b) then self.item = b.clone()
		end 'unpack'
	end 'store'
end 'Shed'

function main() returns ExitCode
	let shed = spawn Shed.create(Box.create(0))
	try shed.store(Parcel.box(Box.create(1))) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then settle(back)
			cancelled(back) then settle(back)
		end 'why'
	end 'refused'
	shed.handle.shutdown()
	shed.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-handed-back-linear-argument-goes-to-an-isolated-parameter -->
The failed send hands `back` over as an owned value, so the handler passes it to a function that takes an `isolated` union.
```maxon
typealias Count = int(0 to 1000)

type Pad
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function fin(destructs self)
		print("fin {self.n}\n")
	end 'fin'
end 'Pad'

union Parcel
	pad(p Pad)
	none
end 'Parcel'

function settle(consumes p Parcel)
	match consumes p 'which'
		pad(x) then x.fin()
		none then print("none\n")
	end 'which'
end 'settle'

service Counter
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes p Parcel)
		self.seen = 1
		match consumes p 'which'
			pad(x) then x.fin()
			none then print("none\n")
		end 'which'
	end 'take'
end 'Counter'

function main() returns ExitCode
	let counter = spawn Counter.create()
	try counter.take(Parcel.pad(Pad.create(2))) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then settle(back)
			cancelled(back) then settle(back)
		end 'why'
	end 'refused'
	counter.handle.shutdown()
	counter.wait()
	return 0
end 'main'
```
```stdout
fin 2
```
```exitcode
0
```

<!-- test: a-local-moved-into-a-union-literal-sent-to-a-service-is-not-written-afterwards -->
`Mp.m1(b)` moves `b` into the union that goes to the service, so the write to `b` after the send would reach a payload the service now owns.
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

service Taker
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(mutates self, consumes m Mp)
		match consumes m 'taken'
			m0(x) then x.fin()
			m1(y) then self.k = y.n
		end 'taken'
	end 'take'
end 'Taker'

function main() returns ExitCode
	let s = spawn Taker.create(0)
	var b = Bx.create(1)

	try s.take(Mp.m1(b)) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then drain(back)
			cancelled(back) then drain(back)
		end 'why'
	end 'refused'

	b.n = 5
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:62:2: use of moved value 'b': its ownership moved to field 'y'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-whose-field-moved-out-is-not-sent-in-a-message -->
`h.k = t.b` moves the part `b` out of `t`, so `t` is no longer a whole value to send, and the write to `h.k` after the send would reach what the service reads.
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

service TpTaker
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
	let t = Tp.create(1)

	h.k = t.b
	try s.take(t) otherwise ignore
	h.k.n = 4

	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:46:13: 't' lost 't.b', which was moved into field 'k' at line 45, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-local-whose-field-moved-out-is-not-passed-to-a-function-that-sends-it -->
`h.k = t.b` moves the part `b` out of `t`, so handing `t` whole to `relay`, which sends it, is refused at the call.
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

service TpTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function relay(s TpTaker.handle, consumes t Tp)
	try s.take(t) otherwise ignore
end 'relay'

function main() returns ExitCode
	let s = spawn TpTaker.create(0)
	var h = Holder.create()
	let t = Tp.create(1)

	h.k = t.b
	relay(s.handle, t: t)
	h.k.n = 4

	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:21: 't' lost 't.b', which was moved into field 'k' at line 49, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-message-parameter-whose-field-moved-out-is-not-sent-on -->
The behaviour stores `t.b` in its own state, which moves that part out of `t`, so sending `t` on to another service is refused.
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

service TpTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

service Forwarder
	var keep as Bx
	var out as TpTaker.handle

	static function create(consumes out TpTaker.handle) returns Self
		return Self{keep: Bx.create(0), out: out}
	end 'create'

	export function put(mutates self, consumes t Tp)
		self.keep = t.b
		try self.out.take(t) otherwise ignore
		self.keep.n = 7
	end 'put'
end 'Forwarder'

function main() returns ExitCode
	var h = Holder.create()
	h.k.n = 1
	let s = spawn TpTaker.create(0)
	let f = spawn Forwarder.create(s.handle)
	try f.handle.put(Tp.create(1)) otherwise ignore

	f.handle.shutdown()
	f.wait()
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:50:21: 't' lost 't.b', which was moved into field 'keep' at line 49, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-local-whose-field-moved-out-is-not-a-spawn-argument -->
`h.k = t.b` moves the part `b` out of `t`, so `t` cannot be the argument of the `spawn` that starts `Keeper`. The later send of `Tp.create(2)` hands over a fresh `Tp` whole.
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

service TpTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

service Keeper
	var t as Tp

	static function create(consumes t Tp) returns Self
		return Self{t: t}
	end 'create'

	export function poke(mutates self)
		self.t.b.n = 3
	end 'poke'
end 'Keeper'

function main() returns ExitCode
	var h = Holder.create()
	let t = Tp.create(1)

	h.k = t.b
	let s = spawn Keeper.create(t)
	try s.handle.poke() otherwise ignore
	h.k.n = 4
	let z = spawn TpTaker.create(0)
	try z.handle.take(Tp.create(2)) otherwise ignore

	s.handle.shutdown()
	s.wait()
	z.handle.shutdown()
	z.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:57:30: 't' lost 't.b', which was moved into field 'k' at line 56, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-reply-whose-field-moved-out-is-not-returned -->
The behaviour moves `t.b` into its own state and then replies with `t`, which has lost that part, so the reply is refused. The later send of `Tp.create(2)` hands over a fresh `Tp` whole.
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

service TpTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

service Maker
	var keep as Bx

	static function create() returns Self
		return Self{keep: Bx.create(0)}
	end 'create'

	export function make(mutates self) returns Tp
		let t = Tp.create(1)

		self.keep = t.b
		return t
	end 'make'
end 'Maker'

function main() returns ExitCode
	var h = Holder.create()
	h.k.n = 1
	let s = spawn Maker.create()
	let t = try await s.handle.make() otherwise panic("make failed")
	print("{t.b.n}\n")
	let z = spawn TpTaker.create(0)
	try z.handle.take(Tp.create(2)) otherwise ignore

	s.handle.shutdown()
	s.wait()
	z.handle.shutdown()
	z.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:51:10: 't' lost 't.b', which was moved into field 'keep' at line 50, so it cannot be used as a whole; use its other fields, or assign 't.b' again first
```

<!-- test: a-type-that-holds-itself-through-a-union-payload-is-refused -->
`U` holds a `Link`, whose `next` payload holds a `U`, so `U` contains itself through a union payload and is refused at its declaration, whatever the services around it do.
```maxon
typealias Num = int(i64.min to i64.max)

type U is noncopyable
	var n as Num
	var link as Link

	static function create(n Num) returns Self
		return Self{n: n, link: Link.stop}
	end 'create'
end 'U'

union Link
	stop
	next(u U)
end 'Link'

service UTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes u U)
		self.seen = u.n
	end 'take'
end 'UTaker'

function relay(s UTaker.handle, consumes u U)
	try s.take(u) otherwise ignore
end 'relay'

function main() returns ExitCode
	let s = spawn UTaker.create(0)
	relay(s.handle, u: U.create(1))
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:6: type 'U' contains a reference cycle (via U → link: Link → next.u: U); hold it through a container, as in 'Array with U', or an interface value
```

<!-- test: a-type-that-holds-itself-through-a-union-payload-is-refused-whichever-is-declared-first -->
The same cycle with `Link` declared first: it is refused the same way, at `Link`, whichever of the two types comes first.
```maxon
typealias Num = int(i64.min to i64.max)

union Link
	stop
	next(u U)
end 'Link'

type U is noncopyable
	var n as Num
	var link as Link

	static function create(n Num) returns Self
		return Self{n: n, link: Link.stop}
	end 'create'
end 'U'

service UTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes u U)
		self.seen = u.n
	end 'take'
end 'UTaker'

function relay(s UTaker.handle, consumes u U)
	try s.take(u) otherwise ignore
end 'relay'

function main() returns ExitCode
	let s = spawn UTaker.create(0)
	relay(s.handle, u: U.create(1))
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:4:7: type 'Link' contains a reference cycle (via Link → next.u: U → link: Link); hold it through a container, as in 'Array with Link', or an interface value
```

<!-- test: a-value-whose-type-holds-itself-through-an-array-is-sent-whole -->
`U` holds an array of `Link`, whose `next` payload holds a `U`, so `U` contains itself through an array. `relay` sends the whole `U` to the service.
```maxon
typealias Num = int(i64.min to i64.max)

type U is noncopyable
	var n as Num
	var links as LinkArray

	static function create(n Num) returns Self
		return Self{n: n, links: LinkArray.create(0)}
	end 'create'
end 'U'

typealias LinkArray = Array with Link

union Link
	stop
	next(u U)
end 'Link'

service UTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes u U)
		self.seen = u.n
	end 'take'
end 'UTaker'

function relay(s UTaker.handle, consumes u U)
	try s.take(u) otherwise ignore
end 'relay'

function main() returns ExitCode
	let s = spawn UTaker.create(0)
	relay(s.handle, u: U.create(1))
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-value-whose-type-holds-itself-through-an-array-is-sent-whole-whichever-is-declared-first -->
The same type with `Link` declared first.
```maxon
typealias Num = int(i64.min to i64.max)

union Link
	stop
	next(u U)
end 'Link'

typealias LinkArray = Array with Link

type U is noncopyable
	var n as Num
	var links as LinkArray

	static function create(n Num) returns Self
		return Self{n: n, links: LinkArray.create(0)}
	end 'create'
end 'U'

service UTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, consumes u U)
		self.seen = u.n
	end 'take'
end 'UTaker'

function relay(s UTaker.handle, consumes u U)
	try s.take(u) otherwise ignore
end 'relay'

function main() returns ExitCode
	let s = spawn UTaker.create(0)
	relay(s.handle, u: U.create(1))
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-plain-payload-of-a-consumed-message-parameter-moves-into-a-field-of-the-service -->
The service's `store` matches its consumed `Parcel` and moves the plain payload `b` into its `item` field.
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

union Parcel
	pad(p Rl)
	box(b Bx)
end 'Parcel'

function settle(consumes p Parcel)
	match consumes p 'which'
		pad(x) then x.fin()
		box then print("box\n")
	end 'which'
end 'settle'

service Shed
	var item as Bx

	static function create(consumes item Bx) returns Self
		return Self{item: item}
	end 'create'

	export function store(mutates self, consumes p Parcel)
		match consumes p 'unpack'
			pad(x) then x.fin()
			box(b) then self.item = b
		end 'unpack'
	end 'store'
end 'Shed'

function main() returns ExitCode
	let shed = spawn Shed.create(Bx.create(0))

	try shed.store(Parcel.box(Bx.create(1))) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then settle(back)
			cancelled(back) then settle(back)
		end 'why'
	end 'refused'

	shed.handle.shutdown()
	shed.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-linear-local-of-a-closed-type-crosses-in-a-message -->
`Rl` holds only a value, so the owned linear local `r` is the whole of its region and crosses.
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

service RlTaker
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(consumes r Rl)
		r.fin()
	end 'take'
end 'RlTaker'

function main() returns ExitCode
	let s = spawn RlTaker.create(0)
	let r = Rl.create(1)
	print("peek {r.code}\n")
	try s.take(r) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'why'
	end 'refused'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```stdout
peek 1
fin 1
```
```exitcode
0
```

<!-- test: a-linear-union-whose-payloads-are-values-or-isolated-crosses-in-a-message -->
Every payload of `Mq` is linear and closed or declared `isolated`, so `Mq` is closed.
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

union Mq
	q0(x Rl)
	q1(y Bx)
end 'Mq'

function drainQ(consumes m Mq)
	match consumes m 'drained'
		q0(x) then x.fin()
		q1 then print("drained\n")
	end 'drained'
end 'drainQ'

service QTaker
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(mutates self, consumes m Mq)
		match consumes m 'taken'
			q0(x) then x.fin()
			q1 then self.k = 1
		end 'taken'
	end 'take'
end 'QTaker'

function main() returns ExitCode
	let s = spawn QTaker.create(0)
	let m = Mq.q1(Bx.create(1))
	drainQ(Mq.q0(Rl.create(2)))
	try s.take(m) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then drainQ(back)
			cancelled(back) then drainQ(back)
		end 'why'
	end 'refused'
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```stdout
fin 2
```
```exitcode
0
```

<!-- test: a-union-local-with-a-plain-payload-crosses-whole-in-a-message -->
`m` holds a plain `Bx` payload that nothing else names, so the whole union moves to the service, which takes the payload out and changes it. The `Rl` that `drain` ends on the sender's side first prints `fin 3`.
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

function raise(consumes y Bx)
	var z = y

	z.n = 2
	print("raised {z.n}\n")
end 'raise'

service Taker
	var k as Num

	static function create(k Num) returns Self
		return Self{k: k}
	end 'create'

	export function take(mutates self, consumes m Mp)
		match consumes m 'taken'
			m0(x) then x.fin()
			m1(y) then raise(y)
		end 'taken'
	end 'take'
end 'Taker'

function main() returns ExitCode
	let s = spawn Taker.create(0)
	let m = Mp.m1(Bx.create(1))

	drain(Mp.m0(Rl.create(3)))
	try s.take(m) otherwise (failure) 'refused'
		match consumes failure 'why'
			serviceStopped(back) then drain(back)
			cancelled(back) then drain(back)
		end 'why'
	end 'refused'

	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```stdout
fin 3
raised 2
```
```exitcode
0
```

<!-- test: a-fresh-unique-local-crosses-though-its-type-is-not-closed -->
`t` holds a fresh value nothing has read, so it is the whole of its region.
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

service TpTaker
	var seen as Num

	static function create(seen Num) returns Self
		return Self{seen: seen}
	end 'create'

	export function take(mutates self, t Tp)
		self.seen = t.b.n
	end 'take'
end 'TpTaker'

function main() returns ExitCode
	var h = Holder.create()
	h.k.n = 1
	let s = spawn TpTaker.create(0)
	let t = Tp.create(1)
	try s.take(t) otherwise ignore
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-owned-linear-parameter-of-a-closed-type-goes-to-an-isolated-parameter -->
A linear parameter is owned by the function, and `Mq` is closed, so `m` goes where an `isolated` value goes.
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

union Mq
	q0(x Rl)
	q1(y Bx)
end 'Mq'

function takeIso(consumes m Mq)
	match consumes m 'taken'
		q0(x) then x.fin()
		q1(y) then print("took {y.n}\n")
	end 'taken'
end 'takeIso'

function relay(consumes m Mq)
	takeIso(m)
end 'relay'

function main() returns ExitCode
	relay(Mq.q0(Rl.create(1)))
	relay(Mq.q1(Bx.create(2)))
	return 0
end 'main'
```
```stdout
fin 1
took 2
```
```exitcode
0
```

<!-- test: a-consuming-receiver-of-a-closed-type-returns-as-isolated -->
`pass` owns its `consuming self`, and `Lc` holds only a value, so `self` fits `returns isolated Lc`.
```maxon
typealias Num = int(i64.min to i64.max)

type Lc
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'

	function pass(consumes self) returns Lc
		return self
	end 'pass'
end 'Lc'

function takeIso(consumes l Lc)
	l.fin()
end 'takeIso'

function main() returns ExitCode
	let l = Lc.create(4)
	takeIso(l.pass())
	return 0
end 'main'
```
```stdout
fin 4
```
```exitcode
0
```

<!-- test: a-field-of-a-lent-parameter-is-not-stored-in-a-result -->
`stash` stores `t.b`, a part of the lent `t`, in the record it returns, which would leave the caller's `q` and the result naming one `Bx`.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var b as Bx

	static function create(consumes b Bx) returns Self
		return Self{b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx

	static function create(consumes keep Bx) returns Self
		return Self{keep: keep}
	end 'create'
end 'Ko'

function stash(t Tq) returns Ko
	var o = Ko.create(Bx.create(0))

	o.keep = t.b
	return o
end 'stash'

function main() returns ExitCode
	var q = Tq.create(Bx.create(2))
	let o = stash(q)

	q.b.n = 3
	print("{q.b.n} {o.keep.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:13: 't.b' is borrowed, not owned, so it cannot be moved into field 'keep'; use 't.b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-handed-to-a-callee-that-keeps-its-field-is-not-written-afterwards -->
`stash` takes `q` whole and keeps `q.b` in the record it returns, so `q` is gone after the call and the write to `q.b` is refused, though the result goes on to a service.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var b as Bx

	static function create(consumes b Bx) returns Self
		return Self{b: b}
	end 'create'
end 'Tq'

type Ko
	var keep as Bx

	static function create(consumes keep Bx) returns Self
		return Self{keep: keep}
	end 'create'
end 'Ko'

service Taker
	static function create() returns Self
		return Self{}
	end 'create'

	export function takeK(mutates self, consumes k Ko)
		var mine = k

		mine.keep.n = 7
	end 'takeK'
end 'Taker'

function stash(consumes t Tq) returns Ko
	var o = Ko.create(Bx.create(0))

	o.keep = t.b
	return o
end 'stash'

function main() returns ExitCode
	let s = spawn Taker.create()
	var q = Tq.create(Bx.create(2))
	let k = stash(q)

	try s.handle.takeK(k) otherwise ignore
	q.b.n = 3
	print("{q.b.n}\n")

	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:53:2: use of moved value 'q': its ownership moved to parameter 't'
```

<!-- test: a-call-that-only-lends-a-local-leaves-it-the-callers-to-write -->
`make` only lends `q` and returns a `Ko` built from it, so `q` stays the caller's to write: `k` is changed on its own, and `q.n` is 2 before the write and 5 after it.
```maxon
typealias Num = int(i64.min to i64.max)

type Tc is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tc'

type Ko
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Ko'

function make(t Tc) returns Ko
	return Ko.create(try t.n + 1 otherwise panic("out of range"))
end 'make'

function main() returns ExitCode
	var q = Tc.create(2)
	print("{q.n}\n")
	var k = make(q) as Ko
	k.n = try k.n + q.n otherwise panic("out of range")
	q.n = 5
	print("{q.n}\n")
	return 0
end 'main'
```
```stdout
2
5
```
```exitcode
0
```

<!-- test: a-callee-that-keeps-a-lent-parameter-in-its-result-is-refused -->
`wrap` stores `t`, which it was only lent, in the `Wrap` it returns, so `q` and the result would name one `Tq`. `shared` moved into `q`, so the final read of it, which a write through `w` would change, is refused too.
```maxon
typealias Num = int(i64.min to i64.max)

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

type Tq is noncopyable
	var b as Bx

	static function create(consumes b Bx) returns Self
		return Self{b: b}
	end 'create'
end 'Tq'

type Wrap is noncopyable
	var t as Tq

	static function create(consumes t Tq) returns Self
		return Self{t: t}
	end 'create'
end 'Wrap'

function wrap(t Tq) returns Wrap
	return Wrap.create(t)
end 'wrap'

function main() returns ExitCode
	let shared = Bx.create(2)
	let q = Tq.create(shared)

	print("{q.b.n}\n")
	var w = wrap(q)

	w.t.b.n = 7
	print("{shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:21: 't' is borrowed, not owned, so it cannot be moved into parameter 't'; 'Tq' cannot be copied ('Tq' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3102: <fragment>:40:10: use of moved value 'shared': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-field-write-of-a-value-keeps-a-local-fresh-for-a-send -->
Writing a number into `b` takes no reference out of it, so the send still finds `b` fresh.
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Keeper
	var total as Count

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes b Box) returns Count
		self.total = try self.total + b.n otherwise panic("out of range")
		return self.total
	end 'take'
end 'Keeper'

function main() returns ExitCode
	let k = spawn Keeper.create()
	var b = Box.create(1)
	b.n = 4
	let got = try await k.take(b) otherwise 0
	print("{got}\n")
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```
