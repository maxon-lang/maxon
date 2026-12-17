---
feature: dead-function-elimination
status: stable
keywords: [dce, dfe, reachability, unreachable, function-value, witness, descriptor]
category: codegen
---

# Dead Function Elimination

## Documentation

A function that cannot be reached from the program's roots is not emitted. The prune runs once, at
the target-neutral backend entry, so x64, arm64 and wasm all inherit it; everything after it — instruction
selection, register allocation, frames, encoding, linking — is work the compiler simply does not do for
code that can never execute.

**Reachability, not a use count.** A function is live iff a root reaches it through a chain of static
edges. Two dead functions that call each other therefore both go, even though each has a caller.

**The roots** are `main` plus every reference no Std op in the module spells: the two functions a
hand-assembled runtime chunk calls by name, and every function named by an `.rdata` slot (a layout
descriptor's `destroyFunc@40`/`copyFunc@48`, a witness table's method slots).

**The edges** are the direct call graph (`call`, `tryCall`) plus `funcAddr` — taking a function's ADDRESS
is a static edge even though the call that consumes it is indirect. That is what keeps a function used
only as a first-class value alive, and it is the arm whose absence is a silent miscompile rather than a
missed optimization.

Only CODE is pruned. `.rdata` is left whole, which is why every function an `.rdata` slot names is rooted
unconditionally: the slot survives, so its target must be there to fill it.

## Tests

<!-- test: unreachable-function-pruned -->
A function nothing calls is not emitted. The emitted code (`--emit-ir`) contains `main` and nothing
else; nothing in the suite pins it.
```maxon
public typealias Integer = int(i64.min to i64.max)

public function unusedHelper(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'unusedHelper'

function main() returns ExitCode
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: unreachable-cone-pruned -->
The whole cone goes, not just its entry: `deadOuter` is unreachable, so `deadInner` — which only
`deadOuter` calls — is unreachable too.
```maxon
public typealias Integer = int(i64.min to i64.max)

public function deadInner(x Integer) returns Integer
	return try x + 1 otherwise panic("out of range")
end 'deadInner'

public function deadOuter(x Integer) returns Integer
	return try deadInner(x) * 2 otherwise panic("out of range")
end 'deadOuter'

function main() returns ExitCode
	return 5
end 'main'
```
```exitcode
5
```

<!-- test: mutually-recursive-dead-pair-pruned -->
Liveness is REACHABILITY, not a use count. `pingDead` and `pongDead` each have a caller — each other —
so a "does anything call this?" test would keep both. Neither is reachable from `main`, so both go.
```maxon
public typealias Integer = int(i64.min to i64.max)

public function pingDead(n Integer) returns Integer
	if n <= 0 'base'
		return 0
	end 'base'
	return pongDead(n - 1)
end 'pingDead'

public function pongDead(n Integer) returns Integer
	return pingDead(try n - 1 otherwise panic("out of range"))
end 'pongDead'

function main() returns ExitCode
	return 3
end 'main'
```
```exitcode
3
```

<!-- test: function-value-target-kept -->
`triple` is never CALLED by name — its only reference is the function value `let f = triple`, which
lowers to the address of a `__fnref_` thunk that forwards to it. Taking a function's address is a static
reachability edge; pruning `triple` here would be a link failure, and pruning the thunk a wrong call.
```maxon
typealias Integer = int(i64.min to i64.max)

function triple(n Integer) returns Integer
	return try n * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	let f = triple
	return try f(14) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: witness-method-kept -->
`Point.digest` is reached only through the `.rdata` witness table `Box`'s constrained `T` dispatches on —
there is no `call` naming it anywhere in the module. It is rooted because the table's method slot names
it.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x * 31 + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3, y: 4))
	return try b.itemDigest() as ExitCode otherwise panic("b.itemDigest() is not an exit code")
end 'main'
```
```exitcode
97
```

<!-- test: descriptor-destructor-kept -->
A `Container with String`'s element destructor is named by ONE thing in the whole program: the
`destroyFunc@40` slot of the instance's `.rdata` layout descriptor, which the shared opaque `Array` body
reads back at runtime and calls indirectly. Pruning it leaves that slot pointing at freed code — so the
exit code alone would not catch it, but the leak gate would (the elements are never released). Proved
alongside a prune: `unusedInThisProgram` in the same file is dropped.
```maxon
typealias Count = int(0 to u64.max)

public typealias Integer = int(i64.min to i64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return self.items.count()
	end 'count'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'
end 'Container'

typealias StringContainer = Container with String

public function unusedInThisProgram(x Integer) returns Integer
	return try x * 9 otherwise panic("out of range")
end 'unusedInThisProgram'

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("a string long enough to need the heap")
	sc.push("and a second one, likewise heap-allocated")
	if sc.count() == 2 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```
