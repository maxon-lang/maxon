---
feature: generic-type-nested-array-typealias
status: experimental
keywords: [generics, typealias, array, nested, uses, with, monomorphization]
category: type-system
---

# Generic Type with Nested Array Typealias

## Documentation

When a generic type declares a typealias that references its type parameter (e.g., `typealias ElementArray = Array with Element`), monomorphization must correctly resolve the element size for array allocation.

## Tests

### Basic generic type with nested array typealias

<!-- test: basic-nested-array -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

typealias SmallInt = int(0 to 100)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray
	export var name as String

	static function create(name String) returns Self
		return Self{items: ElementArray.create(0), name: name.clone()}
	end 'create'

	function count() returns Count
		return self.items.count()
	end 'count'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'
end 'Container'

typealias IntContainer = Container with SmallInt

function main() returns ExitCode
	var ic = IntContainer.create("numbers")
	ic.push(10)
	ic.push(20)
	let c = ic.count()
	if c == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Generic type with string element

<!-- test: string-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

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

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("hello")
	sc.push("world")
	let c = sc.count()
	if c == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Forward a managed element to a consuming sibling method

A method that FORWARDS its type-parameter element argument to a consuming sibling (`add` → `store` → `self.items.push`) must promote-and-consume the managed argument at its OWN concrete call site — otherwise the borrowed String is stored into the owning array and freed by the array's decref, a double-free. The transitive feed fixpoint marks `add`'s `item` a feed because it forwards to `store`'s feed parameter, so `sc.add("alpha")` consumes exactly as `sc.store("alpha")` would.

<!-- test: forward-to-consuming-sibling -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function store(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'store'

	function add(mutates self, item Element) where Element implements Copyable
		self.store(item)
	end 'add'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.add("alpha")
	sc.add("beta")
	return 0
end 'main'
```
```exitcode
0
```

### Multi-hop forward of a managed element

The feed fixpoint closes over a chain of any depth: `a` forwards to `b` forwards to `c` forwards to the array push, so every hop's parameter is a feed and the outermost concrete call promotes-and-consumes.

<!-- test: multi-hop-forward -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function c(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'c'

	function b(mutates self, item Element) where Element implements Copyable
		self.c(item)
	end 'b'

	function a(mutates self, item Element) where Element implements Copyable
		self.b(item)
	end 'a'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.a("alpha")
	return 0
end 'main'
```
```exitcode
0
```

### Trivial-element forward is inert

The SAME forwarding shape on a TRIVIAL element (`Container with SmallInt`) generates no consume traffic — the element owns no heap, so the concrete call borrows it exactly as it would without the fixpoint. This pins that the transitive feed is inert for a trivial instantiation.

<!-- test: trivial-element-forward -->
```maxon
typealias ExitCode = int(0 to 125)

typealias SmallInt = int(0 to 100)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return self.items.count()
	end 'count'

	function store(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'store'

	function add(mutates self, item Element) where Element implements Copyable
		self.store(item)
	end 'add'
end 'Container'

typealias IntContainer = Container with SmallInt

function main() returns ExitCode
	var ic = IntContainer.create()
	ic.add(10)
	ic.add(20)
	let c = ic.count()
	if c == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```


### Double move of an opaque managed element is use-after-move

A generic method that pushes the SAME type-parameter element into `self.items` twice consumes it at the first
push (the array owns it), so the second push is use-after-move — rejected E3102 rather than storing the value
into two array slots that would both free it (the double-free the guard replaces). The shared body move-tracks
the opaque element for every instantiation, so this is rejected uniformly (a type parameter is move-only — it
carries no copy).

<!-- test: double-move-is-use-after-move -->
<!-- skip: language difference: ownership is refused by another rule (docs/DIFFERENCES.md: A value has one owner) -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function pushTwice(item Element)
		self.items.push(item)
		self.items.push(item)
	end 'pushTwice'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.pushTwice("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:19: use of moved value 'item': its ownership moved to another binding at an earlier bind or assignment
```

### Conditionally-moved managed element is dropped, not leaked

A method that pushes a consumed type-parameter element into `self.items` only on one branch leaves it LIVE on
the other. The shared body enrols the element owned and the path-sensitive join drops it once on the un-pushed
edge — through the runtime descriptor gate (`__drop_type_param` reads the instance's `destroyFunc@40`) — so the
String is freed exactly once and the false branch does not leak.

<!-- test: conditional-move-leak-free -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function pushIf(mutates self, item Element, flag bool) where Element implements Copyable
		if flag 'maybe'
			self.items.push(item.clone())
		end 'maybe'
	end 'pushIf'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.pushIf("hello", flag: false)
	return 0
end 'main'
```
```exitcode
0
```

### Conditionally-moved managed element on the taken branch is owned by the array

The same method with the branch TAKEN moves the element into the array, which owns and frees it once. The join
marks it moved on the pushed edge, so no second drop is emitted.

<!-- test: conditional-move-into-array -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function pushIf(mutates self, item Element, flag bool) where Element implements Copyable
		if flag 'maybe'
			self.items.push(item.clone())
		end 'maybe'
	end 'pushIf'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.pushIf("hello", flag: true)
	return 0
end 'main'
```
```exitcode
0
```

### Conditional move on a trivial element is inert

The SAME conditional-push shape on a TRIVIAL element (`Container with SmallInt`) shares the generic body's
runtime drop gate, which reads the instance's `destroyFunc@40` as 0 and destroys nothing — so an int element
left un-pushed owns no heap and the program exits 0, byte-for-byte the same shared body the managed
instantiation runs.

<!-- test: trivial-conditional-move-inert -->
```maxon
typealias ExitCode = int(0 to 125)

typealias SmallInt = int(0 to 100)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function pushIf(mutates self, item Element, flag bool) where Element implements Copyable
		if flag 'maybe'
			self.items.push(item.clone())
		end 'maybe'
	end 'pushIf'
end 'Container'

typealias IntContainer = Container with SmallInt

function main() returns ExitCode
	var ic = IntContainer.create()
	ic.pushIf(10, flag: false)
	return 0
end 'main'
```
```exitcode
0
```

### Move an opaque managed element OUT with `pop`

`pop` MOVES the opaque type-parameter element out of `self.items`: the runtime nulls the vacated slot (so the
array's `__managed_decref` walk skips it) and the caller becomes the sole owner of the returned opaque word. The
shared body has no static type for the element, so the moved-out value is enrolled owned and dropped at scope
exit through the descriptor-gated `__drop_type_param` (`computeTypeDescriptorNeeds` reserves the descriptor off
the same `self.items.pop()` shape). Here `drainOne` pops one of two Strings and drops it; the container drops
the remaining String on `main`'s scope exit — each String is freed exactly once (no leak, no double-free of the
moved-out element).

<!-- test: pop-moves-opaque-element-out -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function drainOne(mutates self) where Element implements Droppable
		_ = try self.items.pop() otherwise return
	end 'drainOne'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("hello string long enough to force a heap allocation")
	sc.push("world string long enough to force a heap allocation")
	sc.drainOne()
	return 0
end 'main'
```
```exitcode
0
```

### Move out through a local bound to the opaque array field

The opaque array field can be aliased to a local (`var arr = self.items`) and moved out through the
local. The descriptor-need pre-scan runs before the body is parsed and cannot resolve the receiver of a
`pop`/`remove`, so it reserves the descriptor for ANY move-out in the shared body — the owned element still
drops through the descriptor-gated `__drop_type_param` whether the receiver is the field directly or a local
bound to it. `drainViaLocal` pops one of two Strings through the local and drops it; the container drops the
survivor — each freed once.

⚠ The alias must be a `var`. `let arr = self.items` is **not legal Maxon**:
`pop` mutates its receiver, and a mutating method on a `let` binding is E3159. The property under test is
that the move-out goes through a LOCAL bound to the field rather than through the field directly.

<!-- test: pop-via-local-binding -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function drainViaLocal() where Element implements Copyable
		var arr = self.items.clone()
		_ = try arr.pop() otherwise return
	end 'drainViaLocal'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("hello string long enough to force a heap allocation")
	sc.push("world string long enough to force a heap allocation")
	sc.drainViaLocal()
	return 0
end 'main'
```
```exitcode
0
```

### Read an opaque managed element with `get` (a borrow)

`get` yields a BORROW of the opaque element: the array keeps ownership, so the borrowed value is dropped by
nothing — the element stays live in the array and is freed once when the container drops. `peekCount` reads
element 0 and then reports the count, which is still 1 (the borrow did not remove it); `main` asserts that and
exits leak-free. A borrow that were mistakenly tracked owned would free the element AND leave the array's walk
to free it again — a double-free the exit-0 run rules out.

The read is a bare `try` STATEMENT rather than `_ = try …`. A container read is a PURE call, so `_ =` does not
license dropping its result (`discarded-results.md`, E3064) — a statement `try` is the spelling that reads an
element for its side effects on nothing and keeps none of it. The
property under test is unchanged: element 0 is still read and its borrow still dropped by nobody.

<!-- test: get-borrows-opaque-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function peekCount() returns Count where Element implements Equatable
		let first = try self.items.get(0) otherwise return 0
		if not self.items.contains(first) then panic("unreachable")
		return self.items.count()
	end 'peekCount'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("a string long enough to force a heap allocation")
	let c = sc.peekCount()
	if c == 1 'stillThere'
		return 0
	end 'stillThere'
	return 1
end 'main'
```
```exitcode
0
```

### Read an opaque managed element with `first` and `last` (borrows)

`first` and `last` are borrows exactly like `get`: they hand back the opaque element without moving it out of
the array. `peekEnds` borrows both ends of a one-element array and drops nothing; the container frees the single
String once on scope exit.

<!-- test: first-last-borrow-opaque-element -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	// Both ends are BOUND and read: an end borrow is a pure read, so discarding one is E3064
	// (`discarded-results.md`), and binding it exercises the same take-and-release this case exists for.
	function peekEnds() returns Element throws ArrayError where Element implements Copyable
		let front = try self.items.first()
		let back = try self.items.last()
		if self.items.count() == 1 'oneElement'
			return front.clone()
		end 'oneElement'
		return back.clone()
	end 'peekEnds'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("only element long enough to force a heap allocation")
	let seen = try sc.peekEnds() otherwise return 1
	return 0 if seen.byteLength() > 0 else 2
end 'main'
```
```exitcode
0
```

### Merge a borrowed and an owned opaque element through a ternary

The two ends disagree about OWNERSHIP: `first()` is an arm-lowered container read that yields a BORROW,
while `last()` is a corpus body whose return discharges the hand-off and gives the caller a `+1`. A ternary
joins them into ONE result phi, which has ONE drop discipline — so the borrowed edge must take a reference
of its own, through the enclosing instance's descriptor (`__retain_type_param`, whose `retainFunc@64` is
`__str_clone` here and 0 for a trivial instantiation). It is the same door a `return` of a borrowed `T`
uses, asked through the same predicate: written as an `if`/`return` pair the case above compiles, and only
the merge edge lacked an answer.

Both arms are taken and each is checked against the element it must hand back — the two-element container
returns its FRONT (the promoted borrow) and the three-element one its BACK (the already-owned edge) — and
the program exits leak-free, so neither String is freed twice and none is stranded.

<!-- test: first-last-borrow-opaque-element-ternary -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function peekEnds() returns Element throws ArrayError where Element implements Copyable
		let front = try self.items.first()
		let back = try self.items.last()
		return front.clone() if self.items.count() == 2 else back.clone()
	end 'peekEnds'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var pair = StringContainer.create()
	pair.push("front element, long enough to force a heap allocation")
	pair.push("back element, also long enough to force a heap allocation")
	let fromBorrowedArm = try pair.peekEnds() otherwise return 1
	var trio = StringContainer.create()
	trio.push("front element, long enough to force a heap allocation")
	trio.push("middle element, long enough to force a heap allocation")
	trio.push("back element, also long enough to force a heap allocation")
	let fromOwnedArm = try trio.peekEnds() otherwise return 2
	if not fromBorrowedArm.equals("front element, long enough to force a heap allocation") 'wrongFront'
		return 3
	end 'wrongFront'
	if not fromOwnedArm.equals("back element, also long enough to force a heap allocation") 'wrongBack'
		return 4
	end 'wrongBack'
	return 0
end 'main'
```
```exitcode
0
```

### Move an opaque managed element OUT with `remove`

`remove(i)` moves the element at index `i` out exactly as `pop` moves the tail: the slot is vacated and the
returned opaque word is owned by the caller. `dropAt` removes and drops element 0 of two Strings; the container
drops the survivor on scope exit — each String freed once.

<!-- test: remove-moves-opaque-element-out -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function dropAt(mutates self) where Element implements Droppable
		_ = try self.items.remove(0) otherwise return
	end 'dropAt'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("first string long enough to force a heap allocation")
	sc.push("second string long enough to force a heap allocation")
	sc.dropAt()
	return 0
end 'main'
```
```exitcode
0
```

### Popping an opaque struct element drops its managed field

When the opaque element is itself a struct that owns a String, moving it out and dropping it must run the
struct's own destructor — the descriptor's `destroyFunc@40` is the struct's `__destruct_<Pair>`, which frees the
nested String. `drainOne` pops one `Pair` of two and drops it (freeing its String); the container drops the
survivor. No String leaks.

<!-- test: pop-opaque-struct-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Integer = int(i64.min to i64.max)

type Pair
	export var name as String
	export var value as Integer

	static function create(name String, value Integer) returns Self
		return Self{name: name.clone(), value: value}
	end 'create'
end 'Pair'

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function drainOne(mutates self) where Element implements Droppable
		_ = try self.items.pop() otherwise return
	end 'drainOne'
end 'Container'

typealias PairContainer = Container with Pair

function main() returns ExitCode
	var pc = PairContainer.create()
	pc.push(Pair.create("first pair string long enough for heap", value: 1))
	pc.push(Pair.create("second pair string long enough for heap", value: 2))
	pc.drainOne()
	return 0
end 'main'
```
```exitcode
0
```

### Reusing a moved-out opaque element is use-after-move

A `pop`/`remove` result is a single-owner move — a type parameter carries no copy — so moving it back into the
array and then using it again is use-after-move, rejected E3102 rather than storing the value into two slots
that would both free it. The shared body move-tracks the opaque element for every instantiation, so the reject
is uniform and needs no codegen (parse-time, so every target agrees).

<!-- test: reuse-moved-out-opaque-element -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function reinsertTwice(mutates self)
		let x = try self.items.pop() otherwise return
		self.items.push(x)
		self.items.push(x)
	end 'reinsertTwice'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("a string long enough to force a heap allocation")
	sc.reinsertTwice()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/generic-type-nested-array-typealias/reuse-moved-out-opaque-element.maxon:19:19: use of moved value 'x': its ownership moved to parameter 'value'
```

### Pop and get on a trivial element are inert

The SAME move-out and read shapes on a TRIVIAL element (`Container with SmallInt`) share the generic body, whose
descriptor `destroyFunc@40` is 0 — so the moved-out int owns no heap and its scope-exit drop destroys nothing.
`drainOne` pops one of two ints and `peek` reads element 0; the program exits 0, byte-for-byte the same shared
body the managed instantiation runs, on every target.

<!-- test: trivial-pop-get-inert -->
```maxon
typealias ExitCode = int(0 to 125)

typealias SmallInt = int(0 to 1000)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function drainOne(mutates self) where Element implements Droppable
		_ = try self.items.pop() otherwise return
	end 'drainOne'

	function peek() where Element implements Equatable
		let first = try self.items.get(0) otherwise return
		if not self.items.contains(first) then panic("unreachable")
	end 'peek'
end 'Container'

typealias IntContainer = Container with SmallInt

function main() returns ExitCode
	var ic = IntContainer.create()
	ic.push(7)
	ic.push(9)
	ic.drainOne()
	ic.peek()
	return 0
end 'main'
```
```exitcode
0
```

### A VALUE `otherwise` on an opaque accessor is rejected

The plain borrow (`get`/`first`/`last`) and move-out (`pop`/`remove`) of an opaque element are supported with a
DIVERGING `otherwise` (`return`/`throw`/`panic`), which never merges a value at the `try` continuation. A VALUE
`otherwise <expr>` DOES merge, and reconciling ownership there (incref the borrowed element, or move/incref the
fallback) is a descriptor-gated operation the shared body cannot pick statically — the element is a raw scalar
for a trivial instantiation (a plain incref would fault) and a managed pointer for another. So a value
`otherwise` on an opaque accessor is a clean E2015; here `pop`
supplies the owned fallback that the following `get` merges. (The concrete-element `try items.get(0) otherwise
Item.create(…)` is unaffected — its element type is known, so the incref-on-get already resolves it.)

<!-- test: opaque-accessor-value-otherwise-rejected -->
<!-- skip: language difference: maxon refuses the program for one of its implementation limits (E2015), which this compiler's layout does not share: its argument slots, type arguments, byte strings, struct backings, try blocks and generic dispatch have no such bound (docs/DIFFERENCES.md) -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(item Element)
		self.items.push(item)
	end 'push'

	function firstOrPopped()
		let owned = try self.items.pop() otherwise return
		let x = try self.items.get(0) otherwise owned
	end 'firstOrPopped'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("first string long enough to force a heap allocation")
	sc.push("second string long enough to force a heap allocation")
	sc.firstOrPopped()
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:19:11: Unsupported: a `try` on an opaque type-parameter array accessor (`get`/`first`/`last`/`pop`/`remove` on an `Array with <type parameter>` field) with a VALUE `otherwise <expr>` — reconciling the borrowed/moved-out element with the fallback at the `try` continuation needs an incref or a copy the shared body cannot pick statically (the element is a raw scalar for a trivial instantiation and a managed pointer for another). Use a DIVERGING `otherwise` (`otherwise return`/`throw`/`panic`) instead — the plain borrow (`get`/`first`/`last`) and move-out (`pop`/`remove`) are supported that way.
```

### Returning an OWNED moved-out opaque element transfers it to the caller

`pop`/`remove` hand back an OWNED opaque element. RETURNING it out of the generic method makes the CALLER its
owner, which is the same `+1` hand-off a `returns String` method makes: the body moves the element out of its
own drop sets and the caller's binding releases it at scope exit. The caller resolves the opaque `T` return
and takes no SECOND reference to it, which would leak. The exit-0 run says
the element is released exactly once: a missed release is exit 101 and a doubled one faults on the poison.

<!-- test: return-owned-opaque-element-transfers-to-the-caller -->
```maxon
typealias ExitCode = int(0 to 125)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function takeOne(mutates self) returns Element
		return try self.items.pop() otherwise panic("empty")
	end 'takeOne'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("alpha string long enough to force a heap allocation")
	let taken = sc.takeOne()
	print("{taken}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha string long enough to force a heap allocation

```

### Clone a managed opaque array field (deep, source freed)

`.clone()` on an opaque `Array with <type parameter>` field DEEP-CLONES each element through the enclosing
instance's descriptor `copyFunc@32`: the shared body compiles once and reads the
element cloner at run time, so the ONE compiled `duplicate` serves every managed instantiation. `makeDuplicate`
builds a `StringContainer`, pushes two heap Strings, clones the field into a FRESH container and returns it; the
source container `a` drops at `makeDuplicate` exit, freeing ITS two Strings. If the clone were shallow (a shared
buffer or shared String pointers), the returned container's Strings would already be freed — reading its count and
then dropping it would double-free (exit 101 / a poison fault). The exit-0 run proves the clone is an
independent deep copy that outlives its source.

<!-- test: opaque-clone-source-freed -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function count() returns Count
		return self.items.count()
	end 'count'

	function duplicate() returns Self where Element implements Copyable
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias StringContainer = Container with String

function makeDuplicate() returns StringContainer
	var a = StringContainer.create()
	a.push("alpha string long enough to force a heap allocation")
	a.push("beta string long enough to force a heap allocation")
	return a.duplicate()
end 'makeDuplicate'

function main() returns ExitCode
	let b = makeDuplicate()
	let c = b.count()
	if c == 2 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### Clone a managed opaque array field with the source AND clone both live

The deep clone and its source are fully independent: both may live at once and both drop at scope exit, each
freeing its own two Strings exactly once. A shallow clone (shared element pointers) would double-free at the
second container's drop — under the free-poison every spec case is built with this is a fault or an exit-101 leak, which the exit-0
run rules out.

<!-- test: opaque-clone-both-live -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function count() returns Count
		return self.items.count()
	end 'count'

	function duplicate() returns Self where Element implements Copyable
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var a = StringContainer.create()
	a.push("alpha string long enough to force a heap allocation")
	a.push("beta string long enough to force a heap allocation")
	let b = a.duplicate()
	let ca = a.count()
	let cb = b.count()
	if ca == 2 'aok'
		if cb == 2 'bok'
			return 0
		end 'bok'
	end 'aok'
	return 1
end 'main'
```
```exitcode
0
```

### Slice a managed opaque array field (deep)

`.slice(start, endIndex: end)` on an opaque array field is the THROWING copy: it forwards the inner slice's
bounds check and deep-clones the sub-range through the descriptor's `copyFunc@32`. `sliceFirst` slices `[0, 1)`
into a fresh container and returns it; the source `a` (two Strings) drops at `buildSliced` exit. The one sliced
String is an independent deep copy — the exit-0 run with the source freed proves it.

<!-- test: opaque-slice-managed -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function count() returns Count
		return self.items.count()
	end 'count'

	function sliceFirst() returns Self where Element implements Copyable
		let s = try self.items.slice(0, endIndex: 1).toArray() otherwise panic("in bounds")
		return Self{items: s}
	end 'sliceFirst'
end 'Container'

typealias StringContainer = Container with String

function buildSliced() returns StringContainer
	var a = StringContainer.create()
	a.push("slice one long enough to force a heap allocation")
	a.push("slice two long enough to force a heap allocation")
	return a.sliceFirst()
end 'buildSliced'

function main() returns ExitCode
	let sliced = buildSliced()
	let c = sliced.count()
	if c == 1 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### Append into a managed opaque array field (deep, source preserved)

`.append(other)` on an opaque array field DEEP-CLONES `other`'s elements into the receiver, leaving `other`
untouched — so both end up sole owners of independent elements. `mergeExtra` appends the container's `extra`
field (two Strings) into its `items` field (one String); the container then owns 1 + 2 = 3 items, and both
fields drop at container drop, each freeing its own Strings exactly once. A shallow append (the appended tail
sharing `extra`'s pointers) would double-free at drop — the exit-0 run rules it out.

<!-- test: opaque-append-managed -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray
	export var extra as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0), extra: ElementArray.create(0)}
	end 'create'

	function pushItem(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'pushItem'

	function pushExtra(mutates self, item Element) where Element implements Copyable
		self.extra.push(item.clone())
	end 'pushExtra'

	function count() returns Count
		return self.items.count()
	end 'count'

	function mergeExtra(mutates self) where Element implements Copyable
		self.items.append(self.extra.clone())
	end 'mergeExtra'
end 'Container'

typealias StringContainer = Container with String

function buildAppended() returns StringContainer
	var dest = StringContainer.create()
	dest.pushItem("dest string long enough to force a heap allocation")
	dest.pushExtra("extra one long enough to force a heap allocation")
	dest.pushExtra("extra two long enough to force a heap allocation")
	dest.mergeExtra()
	return dest
end 'buildAppended'

function main() returns ExitCode
	let appended = buildAppended()
	let c = appended.count()
	if c == 3 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### Clone a managed opaque array of struct-with-String elements

The element cloner reached through `copyFunc@32` may itself cascade: a `Container with Item` (where `Item` owns
a String) clones each element through the synthesized `__clone_Item`, which deep-clones the `name` String. The
struct cloner is referenced ONLY by the descriptor `copyFunc@32` relocation (the shared body names it nowhere),
so this exercises the cloner DCE-root. Source freed, clone survives — exit 0.

<!-- test: opaque-clone-struct-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Item
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Item'

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function count() returns Count
		return self.items.count()
	end 'count'

	function duplicate() returns Self where Element implements Copyable
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias ItemContainer = Container with Item

function makeDuplicate() returns ItemContainer
	var a = ItemContainer.create()
	a.push(Item.create("first item name long enough to force a heap allocation"))
	a.push(Item.create("second item name long enough to force a heap allocation"))
	return a.duplicate()
end 'makeDuplicate'

function main() returns ExitCode
	let b = makeDuplicate()
	let c = b.count()
	if c == 2 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### A trivial opaque instantiation copy is inert

A TRIVIAL instantiation (`Container with SmallInt`) has a `copyFunc@32` of 0, so the opaque-copy wrapper takes
the byte-blit / COW path — a scalar element copies correctly with no cloner. The clone is inert (a plain array
copy) and leak-free on EVERY target, so this case is unrestricted (it runs on wasm too, where the managed cases
are x64-only).

<!-- test: opaque-copy-trivial-inert -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

typealias SmallInt = int(0 to 100)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function count() returns Count
		return self.items.count()
	end 'count'

	function duplicate() returns Self where Element implements Copyable
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias IntContainer = Container with SmallInt

function makeDuplicate() returns IntContainer
	var a = IntContainer.create()
	a.push(10)
	a.push(20)
	return a.duplicate()
end 'makeDuplicate'

function main() returns ExitCode
	let b = makeDuplicate()
	let c = b.count()
	if c == 2 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### Copying an opaque array of a NESTED-CONTAINER instantiation

⭐⭐ **THE OPAQUE HALF, AND THE ROUTE THE CONCRETE CASES CANNOT REACH.** `Container`'s shared body
compiles once against an opaque `Element` and copies each element through the enclosing instance's descriptor
`copyFunc@32`, which holds a SINGLE `(box) -> newBox`. A managed-element container element
(`Array with String`) has a 2-argument copy, so the descriptor stamps the element's per-instance one-argument thunk
(`ProgramSignatures.managedOpaqueArrayElementCloneCallee` → `__clone_<mangled>`), whose body makes that
2-argument call. This is a DIFFERENT stamp from the concrete one
(`Parser.arrayElementCloneValue`, exercised by `array-clone-managed-elements`), which is why the case exists
here and not only there.

⚠ **THE EXIT CODE IS THE WHOLE ASSERTION, AND IT DISCRIMINATES BOTH WAYS.** The source container, its inner
array and both Strings are freed before the duplicate is read, so a byte-blitted copy double-frees them
(`0xC0000005` / 139) and a copy that never happened leaks (exit 101).
Only a real deep clone exits 0 — the inner row cannot be read from outside the shared body, so the answer has
to come from the memory manager rather than from a value.
<!-- test: opaque-copy-of-a-nested-container-instantiation -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Idx = int(0 to 1000)

typealias StringArray = Array with String

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function duplicate() returns Self where Element implements Copyable
		return Self{items: self.items.clone()}
	end 'duplicate'

	function count() returns Idx
		return try self.items.count() as Idx otherwise panic("out of range")
	end 'count'
end 'Container'

typealias NestedContainer = Container with StringArray

function makeDuplicate() returns NestedContainer
	var sa = StringArray.create(0)
	sa.push("a string long enough to force a heap allocation")
	sa.push("a second string, also long enough to allocate")
	var nc = NestedContainer.create()
	nc.push(sa)
	return nc.duplicate()
// nc, its inner array and both String records are freed when this function returns
end 'makeDuplicate'

function main() returns ExitCode
	let dup = makeDuplicate()
	print("{dup.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### Copying an opaque array of a non-deep-cloneable instantiation is rejected

The descriptor `copyFunc@32` can hold only a SINGLE `(box) -> newBox` cloner, so an instantiation whose
managed element has NO cloner at all — an OS handle, which cannot be deep-copied by anything (duplicating one
hands two owners a descriptor whose `__mf_destruct` closes it once) — has nothing to stamp there. Copying such
an opaque array in the shared body would byte-blit a managed pointer and double-free it, so the enclosing
generic type's copy method is rejected with a positioned E2015 when SOME instantiation is not cloneable.
(A DROP-only instantiation of the same shape is fine — it needs no `copyFunc` — and is covered below.)

⛔ **THIS CASE'S ELEMENT CANNOT BE `Array with String`, WHICH IS THE POINT OF THE CASE
ABOVE.** A managed-element container is cloneable, so that program is the POSITIVE case and this one
needs an element the gate refuses. The refusal has to be blamed at the `NestedContainer` line, so the
uncopyable thing must be an instance the program never WROTE (`Array with Handle`, minted by `Container`'s
inner `typealias ElementArray = Array with Element`) — a bare `typealias HandleArray = Array with
__ManagedFile` would be refused at its OWN line instead. One user struct around the handle buys both.

⚠ **THE REFUSAL IS THE LIBRARY'S, BECAUSE `clone` IS NOT ON THE `Array` ROSTER, AND BLAME GIVES IT
THE USER'S SPAN BACK** — `arr.clone()` is the library's own declaration, so this program is refused by the
OPAQUE copy gate inside that body rather than by the concrete gate at the call, and the sentence printed is
the opaque one. What the refusal is POSITIONED at is the user's own instantiation, with `stdlib/Array.maxon`'s
line kept as a `note:`; `specs/array-conditional-conformance-withheld.md` explains that relocation and
the blame edge once, for all four such cases.

<!-- test: opaque-copy-uncopyable-instantiation-rejected -->
<!-- skip: language difference: an open file is a linear value, and nothing closes it but its close (docs/DIFFERENCES.md: An open file is a linear value, and nothing closes it but its close) -->
<!-- tier: stdlib -->
```maxon
typealias ExitCode = int(0 to 125)

type Handle
	export var f as __ManagedFile

	static function create(f __ManagedFile) returns Self
		return Self{f: f}
	end 'create'
end 'Handle'

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(item Element)
		self.items.push(item)
	end 'push'

	function duplicate() returns Self
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias NestedContainer = Container with Handle

function main() returns ExitCode
	var nc = NestedContainer.create()
	var dup = nc.duplicate()
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:30:11: Unsupported: `slice` COPIES each element of an `Array with <type parameter>` field, but this generic type is instantiated with a type whose managed element cannot be deep-cloned — a compiler-owned aggregate (`__ManagedFile`), a base-struct-less generic instance with no runtime copy of its own, an ELEMENT held at an interface type (an element slot is one machine word and a fat pointer is two), or a generic instance that owns one of those. String / struct / boxed-union / container (`Array with int`, `List with String`, `Array with (Array with String)`) / trivial instantiations, a record holding an interface-typed FIELD, and a declared generic's instance whose own substituted fields are all deep-cloneable (`Box with String`), ARE supported.
note: stdlib/Array.maxon:83:32: raised inside the library, on behalf of the construct above
```

### A DROP-only opaque struct element whose own field is not deep-cloneable compiles

`Container with Item` where `Item` is a struct that OWNS a non-deep-cloneable field (`Array with (Array with
String)`) is used DROP-ONLY here — never `.clone()`/`.slice()`/`.append()`. The `copyFunc@32` stamp and its
cloner DCE-root (`rootManagedOpaqueArrayElementClones`) synthesize the element's `__clone_<T>` UNCONDITIONALLY
for every copyable-opaque instance, including a program with no copy site. They must therefore gate on the SAME
full-graph classifier (`typeSupportsDeepClone(asElement: true)`) the copy-site reject uses — NOT the element's
top-level clone strategy: `Item` is `direct` at the top but owns a non-clonable field, so a top-level-only gate
would root a `__clone_Item` the cloner synthesizer cannot build and PANIC on this valid drop-only program
(`noteFieldCloneNeeds`). Gating on the full-graph classifier leaves `Item`'s `copyFunc@32` at 0 (never read —
the element is never copied) while its `destroyFunc@40` still drops it through `__managed_decref`, so the program
compiles and exits 0. (Adding a copy method to this same type is rejected — see the uncopyable-instantiation
test above.)

<!-- test: opaque-drop-only-uncopyable-struct-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias StringArray = Array with String

typealias RowGrid = Array with StringArray

type Item
	export var rows as RowGrid

	static function create() returns Self
		return Self{rows: RowGrid.create(0)}
	end 'create'
end 'Item'

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'
end 'Container'

typealias ItemContainer = Container with Item

function main() returns ExitCode
	var c = ItemContainer.create()
	c.push(Item.create())
	return 0
end 'main'
```
```exitcode
0
```

### An IMPLICIT-self array mutator feeds the opaque element exactly as `self.items.push` does

`items.push(item)` and `self.items.push(item)` are the SAME store — implicit-self resolves the bare field read
to `self.items` — so the whole-program feed fact must be the same for both. Recorded off a `self`-headed token
run only, the implicit spelling left `item` unmarked: the concrete call site handed the array a BORROWED
`.rdata` String it believed it solely owned, and the array's one-shot element drop wrote a refcount into a
read-only section (`0xC0000005`). The mutator call is recognized by its own `<receiver> . push (` shape, so
neither spelling can be the one that is seen.

<!-- test: implicit-self-push-feeds-opaque-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'

	function push(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'push'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("hello")
	sc.push("world")
	let c = sc.count()
	if c == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### An implicit-self mutator feed of a HEAP element is freed once, not twice

The same implicit-self push with an INTERPOLATED (heap) String element. The `.rdata` arm above faults on the
first release because the section is read-only; a heap element takes the OTHER arm of the same missing transfer
— two `__str_decref` on one live record, a genuine double free. Both arms are the one unbalanced `+0` on the way
in, so both are pinned.

<!-- test: implicit-self-push-heap-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'

	function push(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'push'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	for i in 0 upto 3 'fill'
		sc.push("element number {i} of a heap-allocated string")
	end 'fill'
	let c = sc.count()
	if c == 3 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A STATIC factory feeds an opaque element through a LOCAL array

A `static function of(first Element) returns Self` that pushes its type-parameter argument into a LOCAL
`ElementArray` and then hands that array to the returned `Self` durably stores `first`: the array owns the
element wherever the array itself lives, and the instance the static returns owns the array. The sweep once
declared that *"a `static` method has no `self`, so it contributes no direct feed"* — false, and this is the
shape that disproves it. The parameter is recorded as a callee-storage feed and enrolled owned in the shared
body, so the concrete call site transfers.

<!-- test: static-factory-push-into-local-array -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Holder uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function of(first Element) returns Self where Element implements Copyable
		var xs = ElementArray.create(0)
		xs.push(first.clone())
		return Self{items: xs}
	end 'of'

	function count() returns Count
		return items.count()
	end 'count'
end 'Holder'

typealias StringHolder = Holder with String

function main() returns ExitCode
	let h = StringHolder.of("hello")
	let c = h.count()
	if c == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A static factory feed of a HEAP element is freed once, not twice

The static-factory shape with an interpolated (heap) String element — the double-free arm of the same missing
transfer, pinned beside its `.rdata` twin above.

<!-- test: static-factory-push-heap-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Holder uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function of(first Element) returns Self where Element implements Copyable
		var xs = ElementArray.create(0)
		xs.push(first.clone())
		return Self{items: xs}
	end 'of'

	function count() returns Count
		return items.count()
	end 'count'
end 'Holder'

typealias StringHolder = Holder with String

function main() returns ExitCode
	let n = 7
	let h = StringHolder.of("a heap-allocated element numbered {n}")
	let c = h.count()
	if c == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Pushing a POPPED opaque element back into the array frees it once

`self.items.push(self.items.pop())` moves the element OUT (the runtime nulls the vacated slot and the caller
becomes its sole owner) and straight back IN (the array becomes its sole owner again). The moved-out value is an
owned TEMPORARY, so the push must drain it from the statement's pending drops as well as poison a bare-local
source — otherwise the statement drops it once and the array's element walk drops it again, a double free on a
live record.

<!-- test: push-a-popped-opaque-element -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return self.items.count()
	end 'count'

	function push(item Element)
		self.items.push(item)
	end 'push'

	function rotate()
		self.items.push(try self.items.pop() otherwise panic("rotate on an empty container"))
	end 'rotate'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	let sc = StringContainer.create()
	sc.push("a string long enough to force a heap allocation")
	sc.rotate()
	let c = sc.count()
	if c == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Pushing a BORROWED opaque element back into the SAME array

⛔⛔ **AN ELEMENT MOVED INTO AN OPAQUE ARRAY NEED NOT BE A VALUE THIS FRAME OWNS.** What must hold is that
the CONTAINER ends up owning one: `self.items.get(0)` is a BORROW, so the store cannot give a reference
up and TAKES one instead, through the enclosing instance's `retainFunc@64`
(`referenceBorrowedOpaqueElement`). See `specs/generic-opaque-borrowed-element-store.md`, which owns
that rule.

The source array and the destination array are the SAME array here, which is the sharpest arithmetic the
shape offers: it ends holding two slots over one record with a refcount of two, and its own element walk
releases both. A missing retain frees it twice; an unpaired one leaks it.

<!-- test: push-borrowed-opaque-element-takes-a-reference -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max) implements ElementIndex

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

	function duplicateFirst(mutates self) where Element implements Copyable
		self.items.push(try self.items.get(0).clone() otherwise panic("empty container"))
	end 'duplicateFirst'

	function at(i Count) returns Element throws ArrayError where Element implements Copyable
		return try self.items.get(i).clone()
	end 'at'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("a string long enough to force a heap allocation")
	sc.duplicateFirst()
	let copy = try sc.at(1) otherwise return 1
	print("{copy}\n")
	return try sc.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stdout
a string long enough to force a heap allocation
```

### A CONDITIONAL implicit-self feed is dropped on the un-pushed path, not leaked

The half of the rule a wrong answer cannot show: recording the feed without ENROLLING it leaves the caller
transferring a `+1` that nobody releases — a LEAK, which the process-exit gate reports as 101 rather than as a
fault. `addMaybe` pushes on one branch only, so the enrolled opaque parameter is live at the merge on the other
and the join drops it once through the descriptor-gated `__drop_type_param`. Two hundred heap elements are
allocated and none survives.

<!-- test: conditional-implicit-self-feed-leak-free -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function addMaybe(mutates self, item Element, flag bool) where Element implements Copyable
		if flag 'maybe'
			items.push(item.clone())
		end 'maybe'
	end 'addMaybe'

	function count() returns Count
		return items.count()
	end 'count'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var kept = 0 as Count
	for i in 0 upto 200 'loop'
		var sc = StringContainer.create()
		sc.addMaybe("a heap-allocated element numbered {i}", flag: false)
		kept = try kept + sc.count() otherwise panic("out of range")
	end 'loop'
	if kept == 0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A CONDITIONAL static-factory feed is dropped on the un-pushed path, not leaked

The same leak arm with no receiver at all. A `static` whose feed can be left live at an exit reserves the layout
descriptor off its own feed fact rather than off "is this an instance method" — the descriptor-need seed asks
the feed's SINK, so the reservation and the drop are decided by the same fact and cannot disagree.

<!-- test: conditional-static-factory-feed-leak-free -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Holder uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function ofMaybe(first Element, flag bool) returns Self where Element implements Copyable
		var xs = ElementArray.create(0)
		if flag 'maybe'
			xs.push(first.clone())
		end 'maybe'
		return Self{items: xs}
	end 'ofMaybe'

	function count() returns Count
		return items.count()
	end 'count'
end 'Holder'

typealias StringHolder = Holder with String

function main() returns ExitCode
	var kept = 0 as Count
	for i in 0 upto 200 'loop'
		let h = StringHolder.ofMaybe("a heap-allocated element numbered {i}", flag: false)
		kept = try kept + h.count() otherwise panic("out of range")
	end 'loop'
	if kept == 0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Pushing a `for` element of one opaque array into another

A `for … in self.items` element is a BORROW the source array keeps and destroys. Stored into a SECOND opaque
array it takes a reference of its own, so the two arrays hold two references to one record and each releases
the one it holds — the third spelling of the borrow (`get`, an opaque field read, a `for` element), served by
the same `retainFunc@64`.

⛔⛔ **THE BODY IS SOUND AND `main` CALLS IT.** The body is sound rather than unreachable, and `main`
CALLS `copyInto`: without a per-element retain the two element walks free one record twice, and with an unpaired
one the copy leaks.

⭐ The destination is a second container's own `items`, because the parameter is declared
`Container.ElementArray` and an external `StringArray` is `E3005` at the call site — a TYPE gap
rather than an ownership one.

<!-- test: push-for-element-into-second-opaque-array -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max) implements ElementIndex

type Container uses Element
	export typealias ElementArray = Array with Element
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

	function copyInto(mutates dst ElementArray) where Element implements Copyable
		for e in self.items 'each'
			dst.push(e.clone())
		end 'each'
	end 'copyInto'

	function at(i Count) returns Element throws ArrayError where Element implements Copyable
		return try self.items.get(i).clone()
	end 'at'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("a string long enough to force a heap allocation")
	sc.push("a second string, also long enough to force a heap allocation")
	var dst = StringContainer.create()
	sc.copyInto(dst.items)
	let copied = try dst.at(1) otherwise return 1
	let original = try sc.at(1) otherwise return 1
	print("{copied}\n")
	print("{original}\n")
	return try dst.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stdout
a second string, also long enough to force a heap allocation
a second string, also long enough to force a heap allocation
```

### A feed handed to a BORROWING `push` that is not an array's releases what it took

The receiver of a `push`/`set`/`insert` is not resolvable when the feed sweep runs — it precedes every body
parse — so a call on a USER type whose `push` merely borrows marks its argument a feed exactly as a real array
move-in does. The parameter is then enrolled owned and nothing moves it, so it is released at the method's exit
through the descriptor-gated `__drop_type_param`. The two bodies are the same token shape one receiver TYPE
apart, so no pre-scan can separate them.

⭐⭐ **THE BODY IS SOUND; WHAT IT NEEDS IS A DESCRIPTOR RESERVATION.**
The release above is perfectly well-defined; it needs the descriptor to read the destructor out
of, and the reservation's first seed is only for a method whose feed can be left LIVE, which this
straight-line body's cannot. Its receiver `Sink.push(x S) returns S` is a bare type-parameter return, so
`add` ADOPTS the `+1` that hand-off owes (`specs/generic-opaque-call-result.md`) — and the seed for THAT is
what gives `add` a descriptor. The adopted `kept` and the enrolled `item` are then released once each at the
method's exit, through the same descriptor.

⛔ **THE DESCRIPTOR `add` GAINS HAS A NONZERO `destroyFunc@40`**, because `destroyFunc@40` and
`retainFunc@64` are both read off ONE protocol answer (`ProgramSignatures.typeParamOwnershipProtocol`) —
so 100 adds of a heap-built element print and exit **0**, not 101.

<!-- test: feed-into-a-borrowing-user-push-releases-what-it-took -->
```maxon
typealias ExitCode = int(0 to 125)

type Sink uses S
	export var n as ExitCode

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	// `Container.add` DISCARDS this result — the shape under test — so the method must have an effect, or
	// the discard is E3064 (`discarded-results.md`).
	function push(mutates self, x S) returns S where S implements Copyable
		self.n = try self.n + 1 otherwise panic("out of range")
		return x.clone()
	end 'push'
end 'Sink'

type Container uses Element
	typealias ElementSink = Sink with Element
	export var sink as ElementSink

	static function create() returns Self
		return Self{sink: ElementSink.create()}
	end 'create'

	function add(mutates self, item Element) where Element implements Copyable
		_ = self.sink.push(item)
	end 'add'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	var i = 0 as ExitCode
	while i < 100 'addMany'
		sc.add("a string number {i} long enough to force a heap allocation")
		i = i + 1
	end 'addMany'
	print("added\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
added
```

### A TYPE EXTENSION's array mutator feeds the opaque element exactly as the type's own body does

An `extension Container` on a generic type is inside that type's parameter scope, so `items.push(item)`
written there is the same store, marks the same feed and must emit the same program. An unrecognized
extension-body mutator would leave the concrete call site handing the array a String it had not transferred
(exit 139), while the `self.`-spelled twin in the same body exits 0.

⚠ **THE ELEMENTS ARE BUILT AT RUN TIME AND NOT WRITTEN AS LITERALS, DELIBERATELY.** A literal String can live
in `.rdata` and never be freed at all, so a missed transfer over one is silent — a case spelled that way would
pass for the wrong reason. Interpolating a loop-carried `var` gives a genuinely heap-owned record, so a missed
transfer is a double free (SIGSEGV) or an unbalanced drop (exit 101), and the run says which.

⚠ Extension scope is pinned here for a DIRECT feed; the CONDITIONAL form is
`conditional-feed-inside-a-type-extension` below, and a forwarder in an extension body
(`add(item)` → `stash(item)`) is `extension-body-forwarder-feeds-opaque-element`.

<!-- test: extension-body-push-feeds-opaque-element -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'
end 'Container'

extension Container
	function stash(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'stash'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	var sc = StringContainer.create()
	let owned = "heap-built element number {seed} long enough to escape any small-string envelope"
	sc.stash(owned)
	let second = "heap-built element number {seed + 1} long enough to escape any small-string envelope"
	sc.stash(second)
	if sc.count() == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A static that GAINS a forwarded feed keeps the constructor feed it already had

The transitive fixpoint republishes a method's whole consume record, and a receiverless function
reaches it — a `static` is the one kind of function scanned with
`detectFieldStores: true`, so it is the one kind carrying facts the fixpoint never computes: its plain consume
bits, and its `Self{f: p}` CONSTRUCTOR feeds. Rebuilt from the solved nodes alone, `single`'s constructor feed
would vanish the moment `first` made the method a gainer, and the concrete call site would then borrow a
String the box destroys (exit 139). Its direct-feed twin — `xs.push(first)` in place of the forward, so the
method never enters the fixpoint's publish path at all — is the control: one
spelling of the same store cannot cost another parameter its ownership. The fixpoint may only turn feeds ON.

<!-- test: static-forward-keeps-its-constructor-feed -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Holder uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray
	export var single as Element

	static function fill(mutates xs ElementArray, first Element) where Element implements Copyable
		xs.push(first.clone())
	end 'fill'

	static function of(first Element, single Element) returns Self where Element implements Copyable
		var xs = ElementArray.create(0)
		fill(xs, first: first)
		return Self{items: xs, single: single.clone()}
	end 'of'

	function count() returns Count
		return items.count()
	end 'count'
end 'Holder'

typealias StringHolder = Holder with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	let h = StringHolder.of("forwarded element number {seed} long enough to escape the envelope", single: "constructed element number {seed} long enough to escape the envelope")
	if h.count() == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### The same static WITHOUT the forward — the control that was always green

The direct-feed spelling of the case above: `of` pushes into the local array itself rather than through
`fill`, so it never becomes a gainer and the fixpoint never republishes it. It passes, and that is what
makes it the control — the two programs differ only in which method spells the push.

<!-- test: static-direct-feed-keeps-its-constructor-feed -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Holder uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray
	export var single as Element

	static function of(first Element, single Element) returns Self where Element implements Copyable
		var xs = ElementArray.create(0)
		xs.push(first.clone())
		return Self{items: xs, single: single.clone()}
	end 'of'

	function count() returns Count
		return items.count()
	end 'count'
end 'Holder'

typealias StringHolder = Holder with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	let h = StringHolder.of("pushed element number {seed} long enough to escape the envelope", single: "constructed element number {seed} long enough to escape the envelope")
	if h.count() == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### An UNCONDITIONAL extension on a `where`-constrained generic type carries the type's witnesses

⭐⭐ **THE EXTENSION BODY RESERVES THE WITNESS LIST THE CALL SITE SUPPLIES, OR A LEGAL PROGRAM
SEGFAULTS.** An unconditional `extension Pair` has an EMPTY `where` clause of its own, while every caller
of `bothAre` passes the TYPE's `where A is Equatable, B is Equatable` — **2** hidden witness parameters. A
witness-slot count is ABI, so a body that reserved its own clause's **0** would disagree with its callers as
an argument-register mismatch, not a type error: the program would compile clean and the binary segfault
after printing `a=true`. The program is legal: it prints all three lines and exits 0.

⚠ **THE BODY HAS TWO DOORS TO A WITNESS** — an operator such as `self.first == x`, and a call such as
`self.firstIs(x)`. BOTH the reservation and the supply read one derived list
(`ProgramSignatures.witnessConstraintsOfMethod`, the type's constraints then the extension's extras), so
the method-call door needs no check of its own.

<!-- test: unconditional-extension-on-constrained-type-dispatches-a-witness -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

extension Pair
	function bothAre(x A) returns bool
		return self.firstIs(x)
	end 'bothAre'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.bothAre(1) 'c'
		print("both=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
both=true
done
```

### The same, with TWO witnesses actually dereferenced through the unconditional extension

The case above proves the slot COUNT; this one proves the ORDER, because both hidden witnesses are
followed to a real `equals` impl. With the extension's empty clause chosen, `bothAre` would reserve nothing
and read its two forwarded slots off whatever the argument registers happen to hold — the same shape as the
single-witness case, which is what says the count and the order are one rule and not two.

<!-- test: unconditional-extension-forwards-two-witnesses-in-order -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'

	function secondIs(y B) returns bool
		return self.second == y
	end 'secondIs'
end 'Pair'

extension Pair
	function bothAre(x A, y B) returns bool
		if self.firstIs(x) 'f'
			return self.secondIs(y)
		end 'f'
		return false
	end 'bothAre'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.bothAre(1, y: 2) 'c'
		print("both=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
both=true
done
```

### An extension clause DISJOINT from the type's own is a UNION, not a replacement

⛔ **A REPLACE-RULE'S WORST FORM: were the extension's `where A is Comparable` to DISPLACE the type's
`where A is Equatable, B is Equatable` entirely, the body would reserve ONE witness where its callee wants
TWO — and the compiler would not survive its own IR** (a `colorOpForward: use of value … before it was
colored` panic in the register allocator, which is not the allocator's defect at all). The one-variable
control is the SUPERSET case below, which differs in the extension's clause ALONE.

Under the union the body carries `[A is Equatable, B is Equatable, A is Comparable]` — the type's list
FIRST, in declaration order, then the extension's extras — so `self.firstIs(x)`, whose own list is exactly
the type's, forwards slots 0 and 1 and finds them index-aligned by construction.

<!-- test: extension-clause-disjoint-from-the-types-own -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

extension Pair where A implements Comparable
	function firstIsVia(x A) returns bool
		return self.firstIs(x)
	end 'firstIsVia'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.firstIsVia(1) 'c'
		print("via=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
via=true
done
```

### The extension declared BEFORE the type it extends — the ORDER-INDEPENDENCE proof

⭐⭐ **A WITNESS-SLOT COUNT IS ABI, SO IT MAY NOT BE DECIDED BY WHICH DECLARATION THE COMPILER MET FIRST.**
The union is taken where the whole-program struct registry is already complete — `foldExtensionDeclarations`
runs after every file's declarations are folded, which is why `readExtensionHeader` can ask
`extensionTargetOf` about a type declared later at all — so the answer cannot depend on declaration order.
This case is the twin of the disjoint-clause case above with the two declarations exchanged, and it is the
case that fails first if the union is ever computed from a partially folded registry.

<!-- test: extension-declared-before-the-type-it-extends -->
```maxon
typealias Num = int(i64.min to i64.max)

extension Pair where A implements Comparable
	function firstIsVia(x A) returns bool
		return self.firstIs(x)
	end 'firstIsVia'
end 'Pair'

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.firstIsVia(1) 'c'
		print("via=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
via=true
done
```

### CONTROL — an extension clause EQUAL to the type's own

The one shape a replace-rule would be right for, kept as a control on the union: replacing a list with a
copy of itself is the identity, and so is unioning it with itself.

<!-- test: extension-clause-equal-to-the-types-own -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

extension Pair where A implements Equatable, B implements Equatable
	function bothAre(x A) returns bool
		return self.firstIs(x)
	end 'bothAre'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.bothAre(1) 'c'
		print("both=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
both=true
done
```

### CONTROL — an extension clause that is a SUPERSET of the type's own

⚠ **UNDER A REPLACE-RULE THIS ONE WOULD BE GREEN BY LUCK; THE UNION MAKES IT GREEN BY CONSTRUCTION.** Under
a replace-rule the body would carry `[A is Equatable, A is Comparable, B is Equatable]` — the clause's own
source order — while `firstIs` carries the type's `[A is Equatable, B is Equatable]`, so the forward of slot 1
would hand `firstIs` the `A is Comparable` table where the `B is Equatable` one belongs. The program only ever
dereferences slot 0, so the wrong table at slot 1 would never be followed and the run would say nothing. Under
the union the body carries `[A is Equatable, B is Equatable, A is Comparable]` and every prefix aligns.

<!-- test: extension-clause-superset-of-the-types-own -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

extension Pair where A implements Equatable and Comparable, B implements Equatable
	function firstIsVia(x A) returns bool
		return self.firstIs(x)
	end 'firstIsVia'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.firstIsVia(1) 'c'
		print("via=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
via=true
done
```

### CONTROL — an unconditional extension whose body dispatches NO witness

The other half of the trigger: a body that reserves the wrong number of witness slots is harmless while it
never forwards one. It pins that the union reaches the ABI of the methods that need it and of no others.

<!-- test: unconditional-extension-body-that-dispatches-no-witness -->
```maxon
typealias Num = int(i64.min to i64.max)

type Pair uses A, B where A implements Equatable, B implements Equatable
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstIs(x A) returns bool
		return self.first == x
	end 'firstIs'
end 'Pair'

extension Pair
	function firstCopy() returns A where A implements Copyable
		return self.first.clone()
	end 'firstCopy'
end 'Pair'

typealias NumPair = Pair with (Num, Num)

function main() returns ExitCode
	let p = NumPair.create(1, b: 2)
	if p.firstIs(1) 'a'
		print("a=true\n")
	end 'a'
	if p.firstCopy() == 1 'c'
		print("copy=true\n")
	end 'c'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=true
copy=true
done
```

### An INTERFACE extension's body self-calling a descriptor-needing method of a GENERIC conformer

⭐⭐ **THE THIRD FACE OF THE RESERVE/SUPPLY DRIFT, AND THE ONE THAT WOULD ABORT THE COMPILER.** A
layout-descriptor need computed over ONE type declaration's own body would never let a method contributed
by an `extension` reserve the slot. `Bag.absorb` copies an opaque array and reserves a descriptor;
`Bag.absorbTwice`, declared in an `extension Appendable`, calls it on `self`. Were its need not computed,
the compiler would panic — `forwardCallerLayout: caller 'Bag.absorbTwice' has no layout descriptor to
forward to 'Bag.absorb'`, no position, no `error E….` — on a legal program that runs to exit 0.

⚠ An INTERFACE extension is the sharpest form of it: its body is monomorphized per conformer, and
`openExtensionBodyScope` deliberately leaves `enclosingTypeParams` EMPTY there (its own header argues why —
an associated type is bound concretely per conformer and must not resolve as the conformer's type
parameter). So a reservation gate testing exactly that field could not even ask the question. The
need is a WHOLE-PROGRAM fixpoint keyed by qualified method name, and `Bag.absorbTwice`'s self-call edge
to `Bag.absorb` is an edge like any other.

<!-- test: interface-extension-body-forwards-a-descriptor -->
```maxon
typealias Count = int(0 to u64.max)

typealias Integer = int(i64.min to i64.max)

interface Appendable uses Func
	function opsCount() returns Count
	function absorb(mutates self, other Func)
end 'Appendable'

extension Appendable
	function absorbTwice(mutates self, a Func, b Func)
		self.absorb(a)
		self.absorb(b)
	end 'absorbTwice'
end 'Appendable'

type Bag uses Op implements Appendable with Integer where Op implements Copyable
	typealias OpArray = Array with Op
	export var ops as OpArray

	static function create() returns Self
		return Self{ops: OpArray.create(0)}
	end 'create'

	function opsCount() returns Count
		return self.ops.count()
	end 'opsCount'

	function absorb(mutates self, other Integer)
		self.ops.append(self.ops.clone())
	end 'absorb'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var a = IntBag.create()
	a.absorbTwice(1, b: 2)
	if a.opsCount() == 0 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### A CONDITIONAL feed inside a TYPE extension

⛔ **A CONDITIONAL `items.push(item)` INSIDE AN `extension Container` ON A GENERIC TYPE COMPILES ONLY
BECAUSE THE DESCRIPTOR NEED IS COMPUTED WHOLE-PROGRAM.** The residual check fires correctly when a body
drops an opaque feed at a guarded exit and the function has no descriptor to drop it through — but the half
that matters here is the RESERVATION, and an extension method can reserve the slot only off a whole-program
need. With that need computed, `Container.stashIf` reserves it and the program compiles.

⚠ It is deliberately the CONDITIONAL form. The straight-line twin
(`extension-body-push-feeds-opaque-element`, above) always consumes its feed and needs no descriptor, so
only this one reaches the guard — the guard is the whole difference.

<!-- test: conditional-feed-inside-a-type-extension -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'
end 'Container'

extension Container
	function stashIf(mutates self, item Element, keep bool) where Element implements Copyable
		if keep 'wanted'
			items.push(item.clone())
		end 'wanted'
	end 'stashIf'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	var sc = StringContainer.create()
	sc.stashIf("heap-built element number {seed} long enough to escape any small-string envelope", keep: true)
	sc.stashIf("heap-built element number {seed + 1} long enough to escape any small-string envelope", keep: false)
	if sc.count() == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### The extension declared BEFORE the type it extends, IN ANOTHER FILE — the descriptor's order proof

⭐⭐ **A DESCRIPTOR PARAMETER IS ABI, SO IT MAY NOT BE DECIDED BY WHICH DECLARATION THE COMPILER MET
FIRST** — the same demand the witness union answers one mechanism over, and a sharper one here, because a
fixpoint run at the moment `parseTypeDeclaration` opens a body, from that body's own tokens, is
*structurally* order-bound: a method declared anywhere else could not be in it whatever the order. The need
is solved once, after `ProgramSignatures.allFilesFolded`, over every generic type body AND every
extension body in the program — so this case, whose extension precedes its type and sits in a file the
sweep reaches first, reserves exactly what the same program written the other way round reserves.

<!-- test: cross-file-extension-before-its-type-reserves-a-descriptor -->
```maxon
// --- file: a_ext.maxon
extension Vault
	function stashIf(mutates self, item Element, keep bool) where Element implements Copyable
		if keep 'wanted'
			items.push(item.clone())
		end 'wanted'
	end 'stashIf'
end 'Vault'
// --- file: b_type.maxon
public typealias Count = int(0 to u64.max)

type Vault uses Element
	typealias ElementArray = Array with Element
	var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'
end 'Vault'
// --- file: main.maxon
typealias StringVault = Vault with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	var sv = StringVault.create()
	sv.stashIf("heap-built element number {seed} long enough to escape any small-string envelope", keep: true)
	sv.stashIf("heap-built element number {seed + 1} long enough to escape any small-string envelope", keep: false)
	if sv.count() == 1 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A CONDITIONAL extension WITHHELD from a conformer contributes NOTHING to the descriptor fixpoint

⛔⛔ **THE WHOLE-PROGRAM FIXPOINT SCANS ONLY THE EXTENSION BODIES A CONFORMER RECEIVES, OR A GHOST METHOD
NAME ERASES A REAL METHOD'S ABI SLOT.** Were `foldExtensionDeclarationInto` to record a `DescriptorScanSite`
for a generic conformer *before* `extensionConformerVerdict` is taken, a `where Item is Comparable` extension
withheld from `Bag` would be walked in `Bag`'s scope and file a `Bag.slotSize` seed — for a method `Bag`
does not have. The fixpoint's columns are keyed by that name alone, so the ghost's `false` would replace the
real `Bag.slotSize`'s `true`, the method would reserve no layout descriptor, and its own `sizeof(T)` would
have nothing to read: a `lowerSizeofType: sizeof(T) in 'Bag.slotSize' but the function carries no layout
descriptor parameter` panic, with no position and no `error E….`, on a legal program that prints `1`.

⚠ **IT CANNOT BE CAUGHT AS A DUPLICATE DECLARATION.** A withheld method publishes no signature at all —
`foldWithheldExtensionMethod` files a `ConditionalExtensionSkip` instead — so E3006 never sees two `Bag.slotSize`
and there is no diagnostic anywhere between the two names colliding and the compiler aborting. The gate is the
VERDICT: a conformer the extension is withheld from is not scanned, because those methods are not its.

<!-- test: a-withheld-conditional-extension-scans-no-descriptor-site -->
```maxon
typealias Num = int(i64.min to i64.max)

interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder where Item implements Comparable
	function slotSize() returns Num
		return 1
	end 'slotSize'
end 'Holder'

type Plain
	export var x as Num

	static function create(x Num) returns Self
		return Self{x: x}
	end 'create'
end 'Plain'

type Bag uses T implements Holder with Plain
	export var value as T
	export var tag as Plain

	static function create(v T, tag Plain) returns Self where T implements Copyable
		return Self{value: v.clone(), tag: tag.clone()}
	end 'create'

	function get() returns Plain
		return self.tag.clone()
	end 'get'

	function slotSize() returns Num
		return sizeof(T)
	end 'slotSize'
end 'Bag'

typealias NumBag = Bag with Num

function main() returns ExitCode
	let b = NumBag.create(7, tag: Plain.create(1))
	print("{b.get().x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### TWO METHOD DECLARATIONS WEARING ONE NAME MERGE THEIR SEEDS — the last one in is not the answer

⛔ **THE FIXPOINT'S COLUMNS ARE KEYED BY `Type.method`, SO A LAST-WRITER-WINS `upsert` WOULD MAKE ONE
DECLARATION THE WHOLE ANSWER.**
`Bag` declares `slotSize()` twice; The compiler keeps the FIRST signature and resolves `b.slotSize()` to it, so the
body that runs is the one reading `sizeof(T)` — while the seed the SECOND declaration records for `Bag.slotSize`
is `false`. Taken alone, it aborts the compiler (`lowerSizeofType: sizeof(T) in 'Bag.slotSize' but the
function carries no layout descriptor parameter`), on a program the oracle compiles and runs (printing `8`).

⭐ **THE MERGE IS A UNION, AND THE DIRECTION IS FORCED BY THE ASYMMETRY OF BEING WRONG.** Reserving a
descriptor no body reads costs one ignored parameter and the supply side still agrees, because it reads the
reservation itself (`LowerMaxonToStd.buildLayoutNeedingFuncs` counts emitted params). NOT reserving one a
body does read has no error path — it aborts the compiler. So `solveDescriptorNeeds`' claim that same-named
methods "share one answer" is MADE true where the columns are filled, rather than assumed.

### Forwarding a BORROWED opaque element to a sibling that stores it takes a reference for it

⛔ **This is the `Map.grow()` double free in its smallest form, and it once COMPILED.** The sibling's
parameter is a callee-storage feed: it is enrolled OWNED and moved into durable storage, so the callee's
whole ownership story rests on the caller having handed over a reference. A borrowed element handed over at
that position is a reference nobody transferred — freed once by the sibling's container and once by the
container it was read out of.

The caller is the only frame that can see the borrow, so that is where the reference is taken
(`handleEscapingBorrowFeed`), through the enclosing instance's layout descriptor.

⭐⭐ **`relay` NEEDS A DESCRIPTOR TO TAKE THE REFERENCE THROUGH.** The forwarded value is an EXPRESSION, so
nothing records the forward itself. The need comes from the CALL the expression is: `items.get(i)` returns a
bare type parameter, and a body that calls such a method ADOPTS the `+1` it hands back and releases it through
the descriptor-gated `__drop_type_param`, so lowering gives that body a layout descriptor. `relay` therefore
carries a descriptor for its own adopted result, and the reference it owes the forward is taken through the
same one.

⚠ **A LEAK WOULD BE WORSE THAN A REFUSAL**, so the case reads the balance: 100 relays of one element print `spare 100` and exit **0**.
The loop is what makes that reading worth having — a per-call leak would be a hundred
records rather than one, and a doubled release faults on the poison byte.

<!-- test: a-borrowed-opaque-element-forwarded-to-a-storing-sibling-is-referenced -->
```maxon
typealias ExitCode = int(0 to 125)

typealias Idx = int(0 to u64.max) implements ElementIndex

type GHolder uses T
	typealias TArray = Array with T
	export var items as TArray
	export var spare as TArray

	static function create() returns Self
		return Self{items: TArray.create(0), spare: TArray.create(0)}
	end 'create'

	function seed(mutates self, s T) where T implements Copyable
		items.push(s.clone())
	end 'seed'

	function stash(mutates self, v T) where T implements Copyable
		spare.push(v.clone())
	end 'stash'

	function relay(mutates self, i Idx) where T implements Copyable
		stash((try items.get(i) otherwise panic("out of range")).clone())
	end 'relay'

	function spareCount() returns Idx
		return spare.count()
	end 'spareCount'
end 'GHolder'

typealias StringHolder = GHolder with String

function main() returns ExitCode
	var h = StringHolder.create()
	h.seed("a value long enough to force a heap allocation")
	var n = 0 as Idx
	while n < 100 'relayMany'
		h.relay(0)
		n = n + 1
	end 'relayMany'
	print("spare {h.spareCount()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
spare 100
```

<!-- test: extension-body-forwarder-feeds-opaque-element -->
```maxon
typealias Count = int(0 to u64.max)

type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function count() returns Count
		return items.count()
	end 'count'
end 'Container'

extension Container
	function stash(mutates self, item Element) where Element implements Copyable
		items.push(item.clone())
	end 'stash'

	function add(mutates self, item Element) where Element implements Copyable
		stash(item)
	end 'add'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var seed = 0 as Count
	while seed < 3 'grow'
		seed = seed + 1
	end 'grow'
	var sc = StringContainer.create()
	let owned = "heap-built element number {seed} long enough to escape any small-string envelope"
	sc.add(owned)
	let second = "heap-built element number {seed + 1} long enough to escape any small-string envelope"
	sc.add(second)
	if sc.count() == 2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A closure in a generic method calls a method that needs the layout descriptor through an untyped receiver

<!-- test: a-closure-in-a-generic-method-calls-a-descriptor-reader-through-a-result -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (docs/DIFFERENCES.md: A `let` is a read-only place) -->
The closure calls `self.make().stash(y)`; `make()` returns a typealias instance, so the receiver of `stash` is a call's result. `stash` stores a borrowed element and so reads the descriptor, which the closure takes from its environment and the method forwards from its own.
```maxon
type Inner uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function stash(item T) returns Count
		self.items.push(item)
		return self.items.count()
	end 'stash'
end 'Inner'

type Outer uses T
	typealias Held = Inner with T
	var held as Held

	static function create() returns Self
		return Self{held: Held.create()}
	end 'create'

	function make() returns Held
		return held
	end 'make'

	function run(x T) returns Count
		let f = function(y T) gives self.make().stash(y)
		_ = f(x)
		return f(x)
	end 'run'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	let s = "closure payload number one is long enough to live on the heap"
	let n = o.run(s)
	if n == 2 'twice'
		return 0
	end 'twice'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-closure-calling-a-static-that-reads-sizeof-and-returns-a-concrete-array -->
The static returns an `Array with Count`, a concrete generic instance that is not the instance the static builds, so the call takes the descriptor from the enclosing method. The closure that makes the call holds it.
```maxon
type Box uses T
	export typealias Widths = Array with Count
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	static function widths() returns Widths
		var out = Widths.create(0)
		out.push(sizeof(T))
		return out
	end 'widths'

	function probe() returns Count
		let f = function() gives Self.widths()
		let all = f()
		return try all.get(0) otherwise 0
	end 'probe'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.probe()} {b.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 1
```

<!-- test: a-closure-capturing-a-tuple-of-the-parameter-releases-it -->
The closure captures a `(T, T)` tuple local over `String`, so the environment holds two references that its destructor releases through the descriptor; a leak exits 101.
```maxon
type Twin uses T
	var kept as T

	static function create(kept T) returns Self where T implements Copyable
		return Self{kept: kept.clone()}
	end 'create'

	function first(a T, b T) returns T where T implements Copyable
		let both = (a.clone(), b.clone())
		let f = function() gives both.0.clone()
		return f()
	end 'first'
end 'Twin'

typealias StrTwin = Twin with String

function heapString(a String, b String) returns String
	var sb = ""
	sb = "{sb}{a}"
	sb = "{sb}{b}"
	return sb
end 'heapString'

function main() returns ExitCode
	let t = StrTwin.create(heapString("kept ", b: "long enough to allocate"))
	let a = heapString("first ", b: "long enough to allocate")
	let b = heapString("second ", b: "long enough to allocate")
	print("{t.first(a, b: b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first long enough to allocate
```

<!-- test: a-closure-in-a-generic-type-in-a-sub-directory-calls-a-descriptor-reader -->
The generic type is declared in `sub/`, so its methods are named through the directory; the closure's call to `width` still has to reach the descriptor of `viaClosure`.
```maxon
// --- file: sub/box.maxon
typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

type Box uses T
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function width() returns Count
		return sizeof(T)
	end 'width'

	function viaClosure() returns Count
		let f = function() gives self.width()
		return f()
	end 'viaClosure'
end 'Box'

export function probe() returns Count
	return try SmallBox.create().viaClosure() * 10 + FlagBox.create().viaClosure() otherwise panic("out of range")
end 'probe'

// --- file: main.maxon
function main() returns ExitCode
	print("{sub.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
81
```

<!-- test: a-closure-in-an-extension-method-of-a-generic-type-calls-a-descriptor-reader -->
```maxon
type Box uses T
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function width() returns Count
		return sizeof(T)
	end 'width'
end 'Box'

extension Box
	function viaClosure() returns Count
		let f = function() gives self.width()
		return f()
	end 'viaClosure'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.viaClosure()} {b.viaClosure()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 1
```

<!-- test: a-closure-calls-a-generic-method-that-reads-the-descriptor -->
`size` is the method that reads `sizeof(T)`, and a closure calls it.
```maxon
type Box uses T
	export typealias Items = Array with Count
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function sizeFlag(flag bool) returns Count
		return 1 if flag else 0
	end 'sizeFlag'

	function size(items Items) returns Count
		return sizeof(T) + items.count()
	end 'size'

	function viaClosure() returns Count
		var items = Items.create(0)
		items.push(1)
		let f = function() gives self.size(items)
		return f()
	end 'viaClosure'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.viaClosure()} {b.viaClosure()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 2
```

<!-- test: a-closure-calls-the-statics-of-a-generic-type -->
The instance `own` and the two statics `m` and `mPlus` are three declarations. A closure that calls a static reads it back by the static's own declaration.
```maxon
type Box uses T
	export var n as Count

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function own() returns Count
		return self.n
	end 'own'

	static function m(b SmallBox) returns Count
		return try sizeof(T) + b.n otherwise panic("out of range")
	end 'm'

	static function mPlus(b SmallBox, extra Count) returns Count
		return try sizeof(T) + b.n + extra otherwise panic("out of range")
	end 'mPlus'

	function viaClosure(other SmallBox) returns Count
		let f = function() gives Self.mPlus(other, extra: 1)
		return f()
	end 'viaClosure'

	function viaClosureOneArgument(other SmallBox) returns Count
		let f = function() gives Self.m(other)
		return f()
	end 'viaClosureOneArgument'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.viaClosure(a)} {b.viaClosure(a)} {a.viaClosureOneArgument(a)} {b.viaClosureOneArgument(a)} {a.own()} {SmallBox.m(a)} {FlagBox.mPlus(a, extra: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 5 11 4 3 11 6
```

<!-- test: the-parameter-default-of-a-second-generic-method-reads-sizeof -->
`widthText` declares its own defaulted parameter. Its default is a helper function named after the method, and that helper reads the enclosing instance's layout descriptor like the method it belongs to.
```maxon
typealias Level = int(0 to 125)

type Gauge uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function width(n Level, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try n + extra otherwise panic("out of range")
	end 'width'

	function widthText(n String, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try (n.count() as Level) + extra otherwise panic("out of range")
	end 'widthText'

	function probe() returns Level
		return self.widthText("ab")
	end 'probe'
end 'Gauge'

typealias IntGauge = Gauge with Level

function main() returns ExitCode
	let g = IntGauge.create(3)
	print("{g.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: the-parameter-default-of-a-second-generic-method-builds-a-container -->
```maxon
typealias Level = int(0 to 125)

type Gauge uses T where T implements Droppable
	typealias Held = Array with T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function width(n Level, held Held = Held.create(0)) returns Level
		return try n + (held.count() as Level) otherwise panic("out of range")
	end 'width'

	function widthText(n String, held Held = Held.create(0)) returns Level
		return try (n.count() as Level) + (held.count() as Level) otherwise panic("out of range")
	end 'widthText'

	function probe() returns Level
		return self.widthText("abcd")
	end 'probe'
end 'Gauge'

typealias IntGauge = Gauge with Level

function main() returns ExitCode
	let g = IntGauge.create(3)
	print("{g.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: a-function-typed-parameter-default-names-its-own-types-alias-beside-another-types -->
Two generic types each declare a `Transform` of their own. A default value and a closure written at a call each take the alias of the type that declares the method.
```maxon
typealias Level = int(0 to 125)

type Other uses U
	typealias Transform = function(Count) returns Count
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(f Transform, n Count) returns Count
		return f(f(n))
	end 'twice'
end 'Other'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Box uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Box'

typealias LevelBox = Box with Level

typealias LevelOther = Other with Level

function main() returns ExitCode
	let b = LevelBox.create(3)
	let o = LevelOther.create(3)
	print("{b.run(5)} {b.run(5, f: function(x) gives try x + 2 otherwise panic("out of range"))} {o.twice(function(x) gives try x * 3 otherwise panic("out of range"), n: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 7 18
```

<!-- test: a-default-names-the-alias-of-the-type-declared-before-another-types-alias -->
The same two types with the default on the one declared first. `Other.twice` fills `triple`, a `function(Count)`, and `Box.run` still takes the `function(Level)` of the type declared last.
```maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

type Other uses U
	typealias Transform = function(Count) returns Count
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Other'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Box uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Box'

typealias LevelBox = Box with Level

typealias LevelOther = Other with Level

function main() returns ExitCode
	let b = LevelBox.create(3)
	let o = LevelOther.create(3)
	print("{o.twice(2)} {o.twice(2, f: function(x) gives try x + 1 otherwise panic("out of range"))} {b.run(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 4 6
```

<!-- test: a-default-names-an-alias-declared-below-the-method-that-spells-it -->
The member `typealias` written after the method whose parameter spells it, in the type declared first.
```maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

type Late uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
	typealias Transform = function(Count) returns Count
end 'Late'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Early uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Early'

typealias LevelEarly = Early with Level

typealias LevelLate = Late with Level

function main() returns ExitCode
	let e = LevelEarly.create(3)
	let l = LevelLate.create(3)
	print("{l.twice(2)} {e.run(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 6
```

<!-- test: an-extension-default-names-the-alias-of-the-extension-declared-before-another -->
Two types each extended with a `Transform` of their own, the one that spells `Count` first and the one that spells `Level` last. Each default fills its own extension's alias.
```maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Plain uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Plain'

extension Plain
	typealias Transform = function(Count) returns Count

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Plain'

type Leveled uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Leveled'

extension Leveled
	typealias Transform = function(Level) returns Level

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Leveled'

typealias LevelLeveled = Leveled with Level

typealias LevelPlain = Plain with Level

function main() returns ExitCode
	let l = LevelLeveled.create(3)
	let p = LevelPlain.create(3)
	print("{p.twice(2)} {p.twice(2, f: function(x) gives try x + 1 otherwise panic("out of range"))} {l.run(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 4 6
```

<!-- test: an-extension-default-names-the-alias-of-the-extension-declared-after-another -->
The same two extensions with the order swapped, so the one that spells `Count` is declared last.
```maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Plain uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Plain'

type Leveled uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Leveled'

extension Leveled
	typealias Transform = function(Level) returns Level

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Leveled'

extension Plain
	typealias Transform = function(Count) returns Count

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Plain'

typealias LevelLeveled = Leveled with Level

typealias LevelPlain = Plain with Level

function main() returns ExitCode
	let l = LevelLeveled.create(3)
	let p = LevelPlain.create(3)
	print("{p.twice(2)} {p.twice(2, f: function(x) gives try x + 1 otherwise panic("out of range"))} {l.run(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 4 6
```

<!-- test: an-alias-over-the-type-parameter-types-a-field-and-a-parameter-beside-another-types -->
An alias over the type parameter, a field typed with it and a parameter typed with it, in two generic types that name the member `Step`.
```maxon
typealias Level = int(0 to 125)

type Pipe uses T
	typealias Step = function(T) returns T
	var step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function through(x T) returns T
		let f = self.step
		return f(x)
	end 'through'

	function chain(x T, g Step) returns T where T implements Droppable
		let f = self.step
		return g(f(x))
	end 'chain'
end 'Pipe'

type Gate uses U
	typealias Step = function(U) returns U
	var step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function through(x U) returns U
		let f = self.step
		return f(x)
	end 'through'
end 'Gate'

typealias CountPipe = Pipe with Count

typealias LevelGate = Gate with Level

function main() returns ExitCode
	let p = CountPipe.create(function(x Count) gives try x * 3 otherwise panic("out of range"))
	let g = LevelGate.create(function(x Level) gives try x + 1 otherwise panic("out of range"))
	print("{p.through(2)} {p.chain(2, g: function(x Count) gives try x + 1 otherwise panic("out of range"))} {g.through(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 7 6
```

<!-- test: a-default-names-its-own-types-alias-when-the-other-type-is-in-another-file -->
The two types in two files, so the file order the loader walks decides which `Transform` is last.
```maxon
// --- file: a.maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

type Other uses U
	typealias Transform = function(Count) returns Count
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Other'

// --- file: b.maxon
function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Box uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Box'

// --- file: main.maxon
typealias LevelBox = Box with Level

typealias LevelOther = Other with Level

function main() returns ExitCode
	let b = LevelBox.create(3)
	let o = LevelOther.create(3)
	print("{o.twice(2)} {o.twice(2, f: function(x) gives try x + 1 otherwise panic("out of range"))} {b.run(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 4 6
```

<!-- test: three-directories-each-declare-a-transform-and-the-last-declares-it-in-an-extension -->
Three directories each declare `Transform`, the first two in the bodies of their types and the third in `extension` bodies, which the compile publishes after the contested names are settled. Every directory reads its own, whatever else is compiled with it.
```maxon
// --- file: one/main.maxon
typealias Level = int(0 to 125)

type Other uses U
	typealias Transform = function(Count) returns Count
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(f Transform, n Count) returns Count
		return f(f(n))
	end 'twice'
end 'Other'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Box uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Box'

typealias LevelBox = Box with Level

typealias LevelOther = Other with Level

export function runOne() returns ExitCode
	let b = LevelBox.create(3)
	let o = LevelOther.create(3)
	print("{b.run(5)} {b.run(5, f: function(x) gives try x + 2 otherwise panic("out of range"))} {o.twice(function(x) gives try x * 3 otherwise panic("out of range"), n: 2)}\n")
	return 0
end 'runOne'

// --- file: two/main.maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

type Late uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
	typealias Transform = function(Count) returns Count
end 'Late'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Early uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Early'

typealias LevelEarly = Early with Level

typealias LevelLate = Late with Level

export function runTwo() returns ExitCode
	let e = LevelEarly.create(3)
	let l = LevelLate.create(3)
	print("{l.twice(2)} {e.run(5)}\n")
	return 0
end 'runTwo'

// --- file: three/main.maxon
typealias Level = int(0 to 125)

function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Plain uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Plain'

extension Plain
	typealias Transform = function(Count) returns Count

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Plain'

type Leveled uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Leveled'

extension Leveled
	typealias Transform = function(Level) returns Level

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Leveled'

typealias LevelLeveled = Leveled with Level

typealias LevelPlain = Plain with Level

export function runThree() returns ExitCode
	let l = LevelLeveled.create(3)
	let p = LevelPlain.create(3)
	print("{p.twice(2)} {p.twice(2, f: function(x) gives try x + 1 otherwise panic("out of range"))} {l.run(5)}\n")
	return 0
end 'runThree'

// --- file: main.maxon
function main() returns ExitCode
	_ = one.runOne()
	_ = two.runTwo()
	_ = three.runThree()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 7 18
18 6
18 4 6
```

<!-- test: a-type-body-and-an-extension-in-two-directories-each-read-their-own-transform -->
The extension's `Transform` is published after the contested names are settled, and is the second declaration of the name. Each directory reads its own.
```maxon
// --- file: a/main.maxon
typealias Level = int(0 to 125)

function bump(x Level) returns Level
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Box uses T
	typealias Transform = function(Level) returns Level
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(n Level, f Transform = bump) returns Level
		return f(n)
	end 'run'
end 'Box'

typealias LevelBox = Box with Level

export function runA() returns ExitCode
	let b = LevelBox.create(3)
	print("{b.run(5)}")
	return 0
end 'runA'

// --- file: b/main.maxon
function triple(x Count) returns Count
	return try x * 3 otherwise panic("out of range")
end 'triple'

type Plain uses U
	var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Plain'

extension Plain
	typealias Transform = function(Count) returns Count

	function twice(n Count, f Transform = triple) returns Count
		return f(f(n))
	end 'twice'
end 'Plain'

typealias CountPlain = Plain with Count

export function runB() returns ExitCode
	let p = CountPlain.create(3)
	print("{p.twice(2)}")
	return 0
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	_ = a.runA()
	_ = b.runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
618
```

<!-- test: the-default-of-a-second-method-is-filled-at-a-call-from-main -->
```maxon
typealias Level = int(0 to 125)

type Gauge uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function width(n Level, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try n + extra otherwise panic("out of range")
	end 'width'

	function widthText(n String, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try (n.count() as Level) + extra otherwise panic("out of range")
	end 'widthText'
end 'Gauge'

typealias IntGauge = Gauge with Level

typealias FlagGauge = Gauge with bool

function main() returns ExitCode
	let g = IntGauge.create(3)
	let h = FlagGauge.create(true)
	print("{g.widthText("abcd")} {h.widthText("abcd")} {g.width(2)} {h.width(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 5 10 3
```

<!-- test: the-default-of-a-second-method-is-filled-at-a-call-from-a-closure -->
```maxon
typealias Level = int(0 to 125)

type Gauge uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function width(n Level, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try n + extra otherwise panic("out of range")
	end 'width'

	function widthText(n String, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try (n.count() as Level) + extra otherwise panic("out of range")
	end 'widthText'

	function viaClosure() returns Level
		let f = function() gives self.widthText("abcd")
		return f()
	end 'viaClosure'
end 'Gauge'

typealias IntGauge = Gauge with Level

typealias FlagGauge = Gauge with bool

function main() returns ExitCode
	let g = IntGauge.create(3)
	let h = FlagGauge.create(true)
	let k = IntGauge.create(4)
	let f = function() gives k.widthText("ab")
	print("{g.viaClosure()} {h.viaClosure()} {f()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 5 10
```

<!-- test: the-default-of-a-second-method-declared-in-an-extension-reads-sizeof -->
```maxon
typealias Level = int(0 to 125)

type Gauge uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Gauge'

extension Gauge
	function width(n Level, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try n + extra otherwise panic("out of range")
	end 'width'

	function widthText(n String, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try (n.count() as Level) + extra otherwise panic("out of range")
	end 'widthText'

	function probe() returns Level
		return self.widthText("abcd")
	end 'probe'
end 'Gauge'

typealias IntGauge = Gauge with Level

typealias FlagGauge = Gauge with bool

function main() returns ExitCode
	let g = IntGauge.create(3)
	let h = FlagGauge.create(true)
	print("{g.probe()} {h.probe()} {g.widthText("ab")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 5 10
```

<!-- test: the-default-of-a-second-static-reads-sizeof -->
```maxon
typealias Level = int(0 to 125)

type Gauge uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function fixed() returns Level
		return 7
	end 'fixed'

	static function width(n Level, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try n + extra otherwise panic("out of range")
	end 'width'

	static function widthText(n String, extra Level = try sizeof(T) as Level otherwise panic("out of range")) returns Level
		return try (n.count() as Level) + extra otherwise panic("out of range")
	end 'widthText'
end 'Gauge'

typealias IntGauge = Gauge with Level

typealias FlagGauge = Gauge with bool

function main() returns ExitCode
	let g = IntGauge.create(3)
	print("{g.fixed()} {IntGauge.widthText("abcd")} {FlagGauge.widthText("abcd")} {IntGauge.width(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 12 5 10
```

<!-- test: a-closure-in-the-default-of-a-generic-function-instance-named-over-a-range-finds-its-host -->
<!-- skip: language difference: a generic body is checked once against its bounds, never per instance, so what its bounds do not give is refused in the body (docs/DIFFERENCES.md: Generics are checked once against their bounds, never per instantiation) -->
The instance's name holds the `$` of its range-qualified type argument, and so does the name of the closure lifted out of its default helper.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Pred = function(Count) returns bool

function accept(x T, f Pred = function(v Count) gives v > 1) uses T returns bool
	return f(sizeof(T) + (0 if x == x else 1))
end 'accept'

function main() returns ExitCode
	let a = 5 as Integer
	let b = true
	print("{accept(a)} {accept(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```

<!-- test: a-service-message-default-takes-its-subject-from-the-service-not-the-first-argument -->
The message's first written argument is itself a generic instance, over a type that is not the service's. The default reads the service's own `T`.
```maxon
typealias Level = int(0 to 125)

type Cell uses U
	export var item as U

	static function create(item U) returns Self where U implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

typealias IntCell = Cell with Level

service Sink uses T
	var tag as T

	static function create(tag T) returns Self where T implements Copyable
		return Self{tag: tag.clone()}
	end 'create'

	export function put(consumes c IntCell, extra Count = sizeof(T)) returns Count
		return extra + (c.item as Count) * 0
	end 'put'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create(true)
	let n = try await h.put(IntCell.create(5)) otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-service-message-without-arguments-fills-a-default-that-reads-sizeof -->
```maxon
service Sink uses T
	var tag as T

	static function create(tag T) returns Self where T implements Copyable
		return Self{tag: tag.clone()}
	end 'create'

	export function width(extra Count = sizeof(T)) returns Count
		return extra
	end 'width'
end 'Sink'

typealias Small = int(0 to 255)

function main() returns ExitCode
	let h = spawn Sink.create(5 as Small)
	let g = spawn Sink.create(true)
	let a = try await h.width() otherwise 0
	let b = try await g.width() otherwise 0
	print("{a} {b}\n")
	g.handle.shutdown()
	g.wait()
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 1
```

<!-- test: a-factory-with-an-inferred-instance-fills-a-default-that-reads-sizeof -->
```maxon
typealias Small = int(0 to 255)

type Box uses T
	var item as T
	export var n as Count

	static function make(x T, n Count = sizeof(T)) returns Self where T implements Copyable
		return Self{item: x.clone(), n: n}
	end 'make'
end 'Box'

function main() returns ExitCode
	print("{Box.make(5 as Small).n} {Box.make(true).n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 1
```

<!-- test: a-factory-with-an-inferred-instance-fills-a-default-inside-another-generic-type -->
```maxon
typealias Small = int(0 to 255)

type Box uses T
	var item as T
	export var n as Count

	static function make(x T, n Count = sizeof(T)) returns Self where T implements Copyable
		return Self{item: x.clone(), n: n}
	end 'make'
end 'Box'

type Outer uses U
	var tag as U

	static function create(tag U) returns Self where U implements Copyable
		return Self{tag: tag.clone()}
	end 'create'

	function build() returns Count
		return Box.make(5 as Small).n
	end 'build'
end 'Outer'

typealias FlagOuter = Outer with bool

function main() returns ExitCode
	let o = FlagOuter.create(true)
	print("{o.build()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8
```

<!-- test: an-interface-extension-method-takes-the-alias-of-the-conformer-it-was-folded-for -->
`map` is declared once in `extension Iterable` and folded once per conformer; each fold files its `ElementTransform` under the conformer, so an untyped closure takes the element type of the array it is written against.
```maxon
typealias Words = Array with String

typealias Nums = Array with Count

function main() returns ExitCode
	var words = Words.create(0)
	words.push("ab")
	var nums = Nums.create(0)
	nums.push(4)
	let shouted = words.map(function(w) gives "{w}!")
	let doubled = nums.map(function(n) gives try n * 2 otherwise panic("out of range"))
	print("{try shouted.get(0) otherwise ""} {try doubled.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab! 8
```

<!-- test: a-closure-building-the-type-runs-a-field-default-that-reads-sizeof -->
```maxon
type Box uses T
	export var n = sizeof(T) as Count

	static function create() returns Self
		let build = function() gives Self{}
		return build()
	end 'create'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

typealias FlagBox = Box with bool

function main() returns ExitCode
	let a = SmallBox.create()
	let b = FlagBox.create()
	print("{a.n} {b.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 1
```

<!-- test: a-closure-in-a-plain-type-builds-the-type-with-a-field-default -->
```maxon
type Plain
	export var n = 7 as Count

	static function create() returns Self
		let build = function() gives Self{}
		return build()
	end 'create'
end 'Plain'

function main() returns ExitCode
	let p = Plain.create()
	print("{p.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-member-array-of-self-is-one-instance-when-the-generic-type-is-used-through-an-alias -->
A member `typealias Peers = Array with Self` names the enclosing type's own array, and spelling it in a signature and in a body must not mint a second instance of it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'

	static function firstOf(bs Peers) returns T where T implements Copyable
		let first = try bs.get(0) otherwise panic("has one")
		return first.v.clone()
	end 'firstOf'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let boxes = IntBox.peers(5)
	let p = IntBox.firstOf(boxes)
	return try p as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-member-array-of-self-stays-distinct-per-instance -->
Two instances of one generic type each get their own `Peers`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'

	static function firstOf(bs Peers) returns T where T implements Copyable
		let first = try bs.get(0) otherwise panic("has one")
		return first.v.clone()
	end 'firstOf'
end 'Box'

typealias IntBox = Box with Integer

typealias TextBox = Box with String

function main() returns ExitCode
	let ints = IntBox.peers(5)
	let texts = TextBox.peers("five")
	let n = IntBox.firstOf(ints)
	let s = TextBox.firstOf(texts)
	print("{n} {s}\n")
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
```stdout
5 five
```

<!-- test: a-member-array-of-self-releases-a-managed-element -->
The array of boxes a generic body creates through `Peers` drops each box's managed payload, not only the box.
```maxon
type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let texts = TextBox.peers("five")
	print("{texts.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-member-array-of-the-types-own-name-releases-a-managed-element -->
Spelling the enclosing type's own name instead of `Self` is the same element.
```maxon
type Box uses T
	var v as T
	typealias Peers = Array with Box

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let texts = TextBox.peers("five")
	print("{texts.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-member-array-of-self-hands-its-elements-back-as-self -->
An element read out of `Peers` is the enclosing type's own value, so a body may return it as `Self` and read its fields.
```maxon
type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		out.push(Self{v: v.clone()})
		return out
	end 'peers'

	static function top(bs Peers) returns Self where T implements Copyable
		return try bs.get(0).clone() otherwise panic("has one")
	end 'top'

	function held() returns T where T implements Copyable
		return self.v.clone()
	end 'held'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let boxes = TextBox.peers("five")
	let top = TextBox.top(boxes)
	print("{boxes.count()} {top.held()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 five
```

<!-- test: a-member-array-of-self-in-a-plain-type-is-one-instance -->
The same member alias in a type that is not generic.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	var v as Integer
	typealias Peers = Array with Self

	static function peers(v Integer) returns Peers
		var out = Peers.create(0)
		out.push(Self{v: v})
		return out
	end 'peers'

	static function firstOf(bs Peers) returns Integer
		let first = try bs.get(0) otherwise panic("has one")
		return first.v
	end 'firstOf'
end 'Box'

function main() returns ExitCode
	let boxes = Box.peers(5)
	return try Box.firstOf(boxes) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-member-array-of-self-is-not-another-instances -->
One instance's `Peers` is not accepted where another instance's is declared.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'

	static function count(bs Peers) returns Integer
		return bs.count() as Integer
	end 'count'
end 'Box'

typealias IntBox = Box with Integer

typealias FlagBox = Box with bool

function main() returns ExitCode
	let ints = IntBox.peers(5)
	return FlagBox.count(ints) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/generic-type-nested-array-typealias/error.a-member-array-of-self-is-not-another-instances.maxon:25:17: argument type mismatch for 'bs': expected 'Array with (Box with bool)', got 'Array with (Box with Integer)'
```

<!-- test: a-user-generic-of-self-takes-and-hands-back-self -->
A user generic instantiated with `Self` inside the enclosing generic body takes a `Self` value and hands one back, as `Array with Self` does.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses E
	typealias Items = Array with E
	var items as Items

	static function of(e E) returns Self where E implements Copyable
		var items = Items.create(0)
		items.push(e.clone())
		return Self{items: items}
	end 'of'

	function take() returns E where E implements Copyable
		return try self.items.get(self.items.count() - 1).clone() otherwise panic("has")
	end 'take'

	function put(mutates self, e E) where E implements Copyable
		self.items.push(e.clone())
	end 'put'
end 'Holder'

type Box uses T
	var v as T
	typealias Slot = Holder with Self

	static function replaced(v T, w T) returns T where T implements Copyable
		var s = Slot.of(Self{v: v.clone()})
		s.put(Self{v: w.clone()})
		let b = s.take()
		return b.v
	end 'replaced'

	static function wrap(v T) returns Slot where T implements Copyable
		return Slot.of(Self{v: v.clone()})
	end 'wrap'

	static function unwrap(h Slot) returns T where T implements Copyable
		let b = h.take()
		return b.v
	end 'unwrap'
end 'Box'

typealias IntBox = Box with Integer

typealias TextBox = Box with String

function main() returns ExitCode
	let n = IntBox.replaced(1, w: 2)
	let s = TextBox.replaced("one", w: "two")
	let m = IntBox.unwrap(IntBox.wrap(3))
	let t = TextBox.unwrap(TextBox.wrap("three"))
	print("{n} {s} {m} {t}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 two 3 three
```

<!-- test: a-map-column-of-self-takes-a-self-value -->
A `Map` whose value column is `Self` inside the enclosing generic body stores and reads a `Self` value.
```maxon
type Box uses T
	var v as T
	typealias Index = Map with String, Self

	static function index(k String, v T) returns Index where T implements Copyable
		var m = Index.create()
		m.upsert(k.clone(), value: Self{v: v.clone()})
		return m
	end 'index'

	static function at(m Index, k String) returns T where T implements Copyable
		let b = try m.get(k) otherwise panic("has")
		return b.v.clone()
	end 'at'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let m = TextBox.index("k", v: "val")
	print("{TextBox.at(m, k: "k")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
val
```

<!-- test: a-recursive-generic-type-holds-an-array-of-itself -->
`Kids = Array with Self` makes a generic tree node whose children are nodes of the same instance.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node uses T
	var v as T
	typealias Kids = Array with Self
	var kids as Kids

	static function leaf(v T) returns Self where T implements Copyable
		return Self{v: v.clone(), kids: Kids.create(0)}
	end 'leaf'

	function add(mutates self, k Self) where T implements Copyable
		self.kids.push(k.clone())
	end 'add'

	function size() returns Integer
		var n = 1 as Integer
		for k in self.kids 'each'
			n = try n + k.size() otherwise panic("out of range")
		end 'each'
		return n
	end 'size'
end 'Node'

typealias TextNode = Node with String

function main() returns ExitCode
	var root = TextNode.leaf("r")
	root.add(TextNode.leaf("a"))
	root.add(TextNode.leaf("b"))
	print("{root.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-member-array-of-array-of-self-nests -->
An array of arrays of `Self` is one nested instance per generic instance.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	var v as T
	typealias Row = Array with Self
	typealias Grid = Array with (Array with Self)

	static function grid(v T) returns Grid where T implements Copyable
		var row = Row.create(0)
		row.push(Self{v: v.clone()})
		var out = Grid.create(0)
		out.push(row)
		return out
	end 'grid'

	static function corner(g Grid) returns T where T implements Copyable
		let row = try g.get(0) otherwise panic("row")
		let b = try row.get(0) otherwise panic("col")
		return b.v.clone()
	end 'corner'
end 'Box'

typealias TextBox = Box with String

typealias IntBox = Box with Integer

function main() returns ExitCode
	let g = TextBox.grid("c")
	let h = IntBox.grid(6)
	print("{TextBox.corner(g)} {IntBox.corner(h)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
c 6
```

<!-- test: a-member-array-of-self-declared-by-an-extension-of-the-generic-type -->
The member alias may be declared in an `extension` of the generic type.
```maxon
type Box uses T
	var v as T
end 'Box'

extension Box
	typealias Peers = Array with Self

	static function peers(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		return out
	end 'peers'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let texts = TextBox.peers("five")
	print("{texts.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-generic-type-implements-an-interface-with-itself-as-the-associated-type -->
`implements Combiner with Self` binds the associated type to the enclosing type.
```maxon
interface Combiner uses Other
	function combine(o Other) returns Other
end 'Combiner'

type Box uses T implements Combiner with Self where T implements Copyable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	function combine(o Self) returns Self
		return o.clone()
	end 'combine'

	function held() returns T where T implements Copyable
		return self.v.clone()
	end 'held'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let a = TextBox.create("a")
	let b = TextBox.create("b")
	let c = a.combine(b)
	print("{c.held()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
b
```

<!-- test: a-member-array-of-self-in-a-two-parameter-generic-type -->
`Self` over two type parameters is the instance over both, in declaration order.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses K, V
	var k as K
	var v as V
	typealias Peers = Array with Self

	static function peers(k K, v V) returns Peers where K implements Copyable, V implements Copyable
		var out = Peers.create(0)
		out.push(Self{k: k.clone(), v: v.clone()})
		return out
	end 'peers'

	static function keyOf(ps Peers) returns K where K implements Copyable
		let first = try ps.get(0) otherwise panic("has one")
		return first.k.clone()
	end 'keyOf'

	static function valueOf(ps Peers) returns V where V implements Copyable
		let first = try ps.get(0) otherwise panic("has one")
		return first.v.clone()
	end 'valueOf'
end 'Pair'

typealias NamedCount = Pair with (String, Integer)

typealias CountName = Pair with (Integer, String)

function main() returns ExitCode
	let a = NamedCount.peers("one", v: 1)
	let b = CountName.peers(2, v: "two")
	print("{NamedCount.keyOf(a)} {NamedCount.valueOf(a)} {CountName.keyOf(b)} {CountName.valueOf(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
one 1 2 two
```
