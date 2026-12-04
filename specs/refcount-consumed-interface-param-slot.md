---
feature: refcount-consumed-interface-param-slot
status: selfhosted
keywords: [refcount, interface, param, consumed, slot, loop, borrow, memory]
category: memory-safety
---

# Refcount: Consumed Interface Parameter Slot Disposal

## Documentation

An interface-typed value is a 16-byte fat pointer `{value, witness}`. When it is
a function PARAMETER, mem2reg leaves the value half in an unpromoted stack slot
and re-derives it with a `memref.load` at every use — each load is a fresh SSA
value. When the parameter is also CONSUMED (Concept C moves the caller's `+1`
into the callee), the callee owns that single reference and must dispose it
exactly once.

Keying the disposal off any single load is wrong once the slot is loaded more
than once:

- **Pre-loop borrow + loop consume.** A function that borrows the parameter
  once before a loop (e.g. `collectFuncsNeedingRegalloc(regTarget)`) and then
  CONSUMES it inside the loop (e.g. `allocateRegistersForFunc(.., regTarget)` per
  function) would have its owned `+1` released at the *entry borrow's* last use
  by an analysis that attributes the param's death to that one load and never
  sees the later loop loads (separate SSA values). The premature `lastUseDecref`
  frees the object; the loop's re-load then `incref`s freed memory
  (`rc-sanitize: INCREF of freed object … lastUseDecref @ … → INCREF @ …`), or,
  unsanitized, reads a dangling pointer.

- **Straight-line multiple consume.** A function that consumes the parameter at
  two separate call sites (two loads, each moved into a container) would transfer
  the same single `+1` twice — an over-release / double-free at the second
  destructor.

- **No borrow, single loop consume.** Symmetrically, when nothing releases the
  moved-in `+1` at all, it LEAKS once per call.

The compiler treats a consumed interface parameter's value-half slot as SLOT-OWNED
(the same discipline a local interface value gets): the entry param→slot store
is a MOVE, every load is a borrow that `incref`s a fresh reference when it feeds
a consuming call, and the slot's single `+1` is dropped exactly once at each
function exit. This disposes the reference once regardless of how many times the
unpromoted slot is re-loaded.

Both cases run on every target, `wasm32-wasi` included, and return **34** and **22** there as on
every register-frame target: the compiler is move-only and has no `mem2reg`-unpromoted-slot model, so
there is no slot whose content must survive a call.

## Tests

<!-- test: pre-loop-borrow-then-loop-consume -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A consumed interface param borrowed before a loop and consumed inside it must
survive the borrow's last use — the owned `+1` is released once at scope exit,
not at the pre-loop borrow (which would free it before the loop re-reads the
slot).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ItemArray = Array with Integer

interface Payload
	function tag() returns Integer
end 'Payload'

type Desc implements Payload
	export var v as Integer

	static function create(x Integer) returns Desc
		return Self{v: x}
	end 'create'

	function tag() returns Integer
		return self.v
	end 'tag'
end 'Desc'

// Consumes `p` by storing it; destroyed at scope end.
type Holder
	export var p as Payload

	static function create(p Payload) returns Holder
		return Holder{p: p}
	end 'create'

	function run() returns Integer
		return self.p.tag()
	end 'run'
end 'Holder'

// Non-inlined BORROW of `p` (mirrors collectFuncsNeedingRegalloc(regTarget)).
function borrowCount(p Payload, base Integer) returns Integer
	var acc = base
	for _ in 0 upto 2 'r'
		acc = acc + p.tag()
	end 'r'
	return acc
end 'borrowCount'

// Consumes `p` (mirrors allocateRegistersForFunc storing into FunctionRegAllocator).
function forFunc(item Integer, p Payload) returns Integer
	let h = Holder.create(p)
	return h.run() + item
end 'forFunc'

// Pre-loop borrow + early-return guard + per-item loop consume
// (mirrors allocateRegistersWithTarget).
function withTarget(items ItemArray, p Payload) returns Integer
	let n = borrowCount(p, base: items.count() as Integer)
	if n == 0 'empty'
		return 0
	end 'empty'
	var total = 0 as Integer
	for item in items 'each'
		total = total + forFunc(item, p: p)
	end 'each'
	return total + n
end 'withTarget'

function withX64(items ItemArray) returns Integer
	let p = Desc.create(5)
	return withTarget(items, p: p)
end 'withX64'

function main() returns ExitCode
	let items = ItemArray.create(0)
	items.push(1)
	items.push(2)
	items.push(3)
	return withX64(items)
end 'main'
```
```exitcode
34
```

<!-- test: straight-line-multiple-consume -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A consumed interface param moved into two separate containers must copy its `+1`
for all but the last consume, so the single owned reference is not transferred
twice (an over-release at the second destructor).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Payload
	function tag() returns Integer
end 'Payload'

type Desc implements Payload
	export var v as Integer

	static function create(x Integer) returns Desc
		return Self{v: x}
	end 'create'

	function tag() returns Integer
		return self.v
	end 'tag'
end 'Desc'

type Holder
	export var p as Payload

	static function create(p Payload) returns Holder
		return Holder{p: p}
	end 'create'

	function run() returns Integer
		return self.p.tag()
	end 'run'
end 'Holder'

function twice(item Integer, p Payload) returns Integer
	let h1 = Holder.create(p)
	let a = h1.run()
	let h2 = Holder.create(p)
	let b = h2.run()
	return a + b + item
end 'twice'

function driver() returns Integer
	let p = Desc.create(9)
	return twice(4, p: p)
end 'driver'

function main() returns ExitCode
	return driver()
end 'main'
```
```exitcode
22
```
