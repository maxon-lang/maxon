---
feature: regions-freeze
status: experimental
keywords: [freeze, frozen, interface value, generic instance, function value, use after move]
category: semantics
---

# `freeze`

## Documentation

`freeze(x)` consumes the local or the value it is given and turns it into frozen data: the result is shared freely and
never written again, and reading the local afterwards is `E3102`. A local that was written before the `freeze` is frozen
as it stands, because the `freeze` moves it. A frozen holder of an interface value is read back through the interface,
whatever its conformer holds: a function value, a container of function values, a tuple, a generic instance at any
depth the program builds, or a closure that captured a value. A conformer that holds a type with a destructor is refused
where it is put in an interface value (`E3919`), and a message that calls through an interface that does not `require
service` is refused (`E3221`).

## Tests

<!-- test: freeze-of-a-fresh-call-runs -->
`freeze` takes the fresh `Point` the call returns; `plot` only reads its parameter and takes the frozen point and the one written through `cursor` alike.

```maxon
typealias Coord = int(0 to 1024)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function plot(p Point) returns String
	return "({p.x}, {p.y})"
end 'plot'

function main() returns ExitCode
	var cursor = Point.create(0, y: 0)
	cursor.x = 7
	let pinned = freeze(Point.create(2, y: 3))
	print("{plot(pinned)} {plot(cursor)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
(2, 3) (7, 0)
```

<!-- test: freeze-of-a-local-that-was-read-moves-it-into-the-frozen-value -->
`cursor` is read before the `freeze`, and `freeze(cursor)` takes it whole: the local moves into the frozen value, which is read afterwards.

```maxon
typealias Coord = int(0 to 1024)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	var cursor = Point.create(0, y: 0)
	print("{cursor.x}\n")
	let pinned = freeze(cursor)
	print("{pinned.x}\n")
	return 0
end 'main'
```
```stdout
0
0
```
```exitcode
0
```

<!-- test: use-after-freeze -->
`freeze` consumes the local `bag`, so the read of `bag` after it is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Bag
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'

	function size() returns Tally
		return self.total
	end 'size'
end 'Bag'

function main() returns ExitCode
	var bag = Bag.create() as Bag
	bag.add(3)
	let done = freeze(bag)
	let after = bag.size()
	print("{done.size()} {after}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:14: use of moved value 'bag': its ownership moved to parameter 'x'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-of-an-isolated-local-moves-it -->
`let b = a` moves the `Box` from `a` to `b`, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create(1) as Box
	let b = a
	let again = a.n
	print("{b.n} {again}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-freeze/let-of-an-isolated-local-moves-it.maxon:15:14: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-of-an-isolated-local-runs-through-the-new-name -->
After `let b = a` only `b` names the `Box`, and the program reads it through the new name.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create(4) as Box
	let b = a
	print("{b.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: a-filled-var-moved-into-another-var-takes-further-writes -->
A `var` takes the filled bag `chunk` by move, and `add` writes it further.

```maxon
typealias Tally = int(0 to u64.max)

type Bag
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'

	function size() returns Tally
		return self.total
	end 'size'
end 'Bag'

function main() returns ExitCode
	var chunk = Bag.create()
	chunk.add(5)
	var mine = chunk
	mine.add(7)
	print("{mine.size()}\n")
	return 0
end 'main'
```
```stdout
12
```
```exitcode
0
```

<!-- test: freeze-of-an-interface-value-whose-conformers-all-walk-runs -->
`Plain` and every `Gen` the program builds are converted to `Sink`, and a frozen `Holder` of either is read back while a service that was started and ended before the `freeze` has finished.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

type Plain implements Sink
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function total() returns Tally
		return self.n
	end 'total'
end 'Plain'

type Gen uses T implements Sink where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'
end 'Gen'

type Wrap uses T where T implements Droppable
	static function sink(consumes seed T, seen Tally) returns Sink
		return Gen.create(seed, seen: seen)
	end 'sink'
end 'Wrap'

typealias TallyWrap = Wrap with Tally

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let plain = freeze(Holder.create(Plain.create(3)))
	let generic = freeze(Holder.create(TallyWrap.sink(4, seen: 5)))
	print("{plain.sink.total()} {generic.sink.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 5
```

<!-- test: a-frozen-interface-holder-is-read-by-coroutines-without-a-service -->
<!-- procs: 4 -->
<!-- process: own -->
A frozen `Holder` holds a `Labeled` whose conformer has a `String` and an array field, and an `async` coroutine reads it a thousand times, yielding between reads. Nothing is spawned, so no value reaches another strand: the coroutine runs on the spawner's.

```maxon
typealias Tally = int(0 to 1000000)

typealias TallyArray = Array with Tally

interface Labeled
	function label() returns String
end 'Labeled'

type Tag implements Labeled
	let name as String
	let marks as TallyArray

	static function create(consumes name String) returns Self
		var marks = TallyArray.create(0)
		marks.push(1)
		marks.push(2)
		return Self{name: name, marks: marks}
	end 'create'

	function label() returns String
		return "{self.name}:{self.marks.count()}"
	end 'label'
end 'Tag'

type Holder
	let item as Labeled

	static function create(consumes item Labeled) returns Self
		return Self{item: item}
	end 'create'

	function show() returns String
		return self.item.label()
	end 'show'
end 'Holder'

function readFrozen(frozen frozen with Holder) returns Tally
	var total = 0 as Tally
	for _ in 0 upto 1000 'eachRound'
		total = try total + (1 if frozen.show().count() > 0 else 0) otherwise panic("out of range")
		Scheduler.yield()
	end 'eachRound'
	return total
end 'readFrozen'

function main() returns ExitCode
	let frozen = freeze(Holder.create(Tag.create("frozen-tag-with-a-heap-string")))
	let a = async readFrozen(frozen)
	let ra = await a
	print("{frozen.show()} {ra}\n")
	return 0
end 'main'
```
```stdout
frozen-tag-with-a-heap-string:2 1000
```
```exitcode
0
```

<!-- test: a-frozen-interface-holder-is-read-by-two-services -->
<!-- procs: 4 -->
The same frozen `Holder` is handed to two services, which read it three hundred times each at once, so every read of the `Labeled` and its `String` and array steps counts both strands hold.

```maxon
typealias Tally = int(0 to 1000000)

typealias TallyArray = Array with Tally

interface Labeled requires service
	function label() returns String
end 'Labeled'

type Tag implements Labeled
	let name as String
	let marks as TallyArray

	static function create(name String) returns Self
		var marks = TallyArray.create(0)
		marks.push(1)
		marks.push(2)
		return Self{name: name.clone(), marks: marks}
	end 'create'

	function label() returns String
		return "{self.name}:{self.marks.count()}"
	end 'label'
end 'Tag'

type Holder
	let item as Labeled

	static function create(consumes item Labeled) returns Self
		return Self{item: item}
	end 'create'

	function show() returns String
		return self.item.label()
	end 'show'
end 'Holder'

service Reader
	static function create() returns Self
		return Self{}
	end 'create'

	export function passes(frozen frozen with Holder, rounds Tally) returns Tally
		var total = 0 as Tally
		for _ in 1 to rounds 'eachRound'
			total = total + (1 if frozen.show().count() > 0 else 0)
		end 'eachRound'
		return total
	end 'passes'
end 'Reader'

function main() returns ExitCode
	let frozen = freeze(Holder.create(Tag.create("frozen-tag-with-a-heap-string")))
	let one = spawn Reader.create()
	let two = spawn Reader.create()
	let first = try one.passes(frozen.clone(), rounds: 300) otherwise panic("main: a fresh reader accepts its only request")
	let second = try two.passes(frozen.clone(), rounds: 300) otherwise panic("main: a fresh reader accepts its only request")
	let a = await first
	let b = await second
	one.handle.shutdown()
	one.wait()
	two.handle.shutdown()
	two.wait()
	print("{frozen.show()} {a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
frozen-tag-with-a-heap-string:2 300 300
```

<!-- test: error.a-conformer-holding-an-os-handle-is-refused-where-it-is-put-in-an-interface-value -->
`Port` holds a `TcpListener`, which has a destructor, and `open` converts it to `Shape`: an interface value drops what it holds, so the conversion is refused where it is written, before any `Holder` could be frozen over it.

```maxon
typealias Tally = int(0 to u64.max)

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

interface Shape
	function area() returns Tally
end 'Shape'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Port implements Shape
	export let listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Port'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function open(mutates listener TcpListener) returns Shape
	return Port.create(listener)
end 'open'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let held = freeze(Holder.create(Plain.create()))
	print("{held.shape.area()} {open(listener).area()}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:51:2: a value of 'Port' cannot be put in a 'Shape' value, which drops what it holds: 'Port' holds 'TcpListener' in its field 'listener'; 'TcpListener' has a destructor; a 'TcpListener' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: freeze-of-an-interface-whose-generic-conformer-is-built-at-a-function-value-runs -->
`Wrap` converts a `Gen with T` to `Sink` in its generic body, and the program builds `Wrap with Step`, so a `Gen with Step` holding a function value stands at `Sink`; the frozen `Holder` is read back.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

interface Sink
	function total() returns Tally
end 'Sink'

type Gen uses T implements Sink where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'
end 'Gen'

type Wrap uses T where T implements Droppable
	static function sink(consumes seed T, seen Tally) returns Sink
		return Gen.create(seed, seen: seen)
	end 'sink'
end 'Wrap'

typealias StepWrap = Wrap with Step

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let held = freeze(Holder.create(StepWrap.sink(function(n Tally) gives try n + 1 otherwise panic("out of range"), seen: 5)))
	print("{held.sink.total()}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-closure-conformer-is-frozen-and-read-back -->
<!-- process: own -->
`Closure` holds a function value and stands at `Stepper`, and a `Holder` of one is frozen and read back: the closure captured `offset`, and the frozen value answers with it.

```maxon
typealias Tally = int(0 to 1000000)

typealias Step = function(Tally) returns Tally

interface Stepper
	function stepFrom(n Tally) returns Tally
end 'Stepper'

type Closure implements Stepper
	let name as String
	let step as Step

	static function create(consumes name String, consumes step Step) returns Self
		return Self{name: name, step: step}
	end 'create'

	function stepFrom(n Tally) returns Tally
		return try self.step(n) + self.name.count() as Tally otherwise panic("out of range")
	end 'stepFrom'
end 'Closure'

type Holder
	let item as Stepper

	static function create(consumes item Stepper) returns Self
		return Self{item: item}
	end 'create'

	function run(n Tally) returns Tally
		return self.item.stepFrom(n)
	end 'run'
end 'Holder'

function main() returns ExitCode
	let offset = 3 as Tally
	let frozen = freeze(Holder.create(Closure.create("ab", step: function(n) gives try n + offset otherwise panic("out of range"))))
	print("{frozen.run(1)}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: error.a-closure-conformer-read-by-a-service-message-through-an-interface-is-refused -->
A frozen `Holder` of a closure conformer is read back beside a service that holds a second `Holder`. The service's message `run` calls through `Stepper`, whose conformers a message cannot see, so the message is refused where it is declared.

```maxon
typealias Tally = int(0 to 1000000)

typealias Step = function(Tally) returns Tally

interface Stepper
	function stepFrom(n Tally) returns Tally
end 'Stepper'

type Closure implements Stepper
	let name as String
	let step as Step

	static function create(consumes name String, consumes step Step) returns Self
		return Self{name: name, step: step}
	end 'create'

	function stepFrom(n Tally) returns Tally
		return try self.step(n) + self.name.count() as Tally otherwise panic("out of range")
	end 'stepFrom'
end 'Closure'

type Holder
	let item as Stepper

	static function create(consumes item Stepper) returns Self
		return Self{item: item}
	end 'create'

	function run(n Tally) returns Tally
		return self.item.stepFrom(n)
	end 'run'
end 'Holder'

service HolderCell
	let held as Holder

	static function create(consumes held Holder) returns Self
		return Self{held: held}
	end 'create'

	export function run(n Tally) returns Tally
		return self.held.run(n)
	end 'run'
end 'HolderCell'

service Idle
	static function create() returns Self
		return Self{}
	end 'create'

	export function ping() returns Tally
		return 1
	end 'ping'
end 'Idle'

function main() returns ExitCode
	let idle = spawn Idle.create()
	let pong = try await idle.ping() otherwise 0
	let offset = 3 as Tally
	let frozen = freeze(Holder.create(Closure.create("ab", step: function(n) gives try n + offset otherwise panic("out of range"))))
	let cell = spawn HolderCell.create(Holder.create(Closure.create("abc", step: function(n) gives try n + 1 otherwise panic("out of range"))))
	let answer = try await cell.run(1) otherwise 0
	print("{frozen.run(1)} {answer} {pong}\n")
	cell.handle.shutdown()
	cell.wait()
	idle.handle.shutdown()
	idle.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:42:2: the message 'run' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service: it calls through the interface 'Stepper', whose conformers the check cannot see; declare the interface 'requires service' (after its 'extends' and 'where' clauses), which holds every method that meets its requirements to a message's rules, or send the request with this service's handle and handle the reply in another message
```

<!-- test: freeze-of-an-interface-whose-generic-conformer-nests-its-own-instance-runs -->
`Gen with T` stands at `Sink` through `Wrap`'s generic body, and `Gen`'s own `nest` builds a `Gen with (Gen with T)`, an instance one level deeper than its receiver; the `freeze` compiles and runs.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

type Gen uses T implements Sink where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function nest(consumes inner T, seen Tally) returns Tally
		let deeper = Gen.create(Gen.create(inner, seen: seen), seen: try seen + 1 otherwise panic("out of range"))
		return deeper.total()
	end 'nest'
end 'Gen'

type Wrap uses T where T implements Droppable
	static function sink(consumes seed T, seen Tally) returns Sink
		return Gen.create(seed, seen: seen)
	end 'sink'
end 'Wrap'

typealias TallyGen = Gen with Tally

typealias TallyWrap = Wrap with Tally

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let held = freeze(Holder.create(TallyWrap.sink(4, seen: 5)))
	let nested = TallyGen.nest(4, seen: 6)
	print("{held.sink.total()} {nested}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 7
```

<!-- test: freeze-of-an-interface-whose-generic-conformers-name-ever-deeper-instances-runs -->
`Gen with T` stands at `Sink` through `Wrap`'s generic body, and `Gen` and `Pair` name each other over ever-deeper arguments (`Gen with Tally` builds a `Pair with Tally`, whose `keep` names a `Gen with (Box with Tally)`, and so on); the conformers a `Sink` may hold are still decided in finite time, so the `freeze` compiles and runs.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

type Gen uses T implements Sink
	typealias TPair = Pair with T
	var held as T
	var seen as Tally

	static function create(held T, seen Tally) returns Self where T implements Copyable
		return Self{held: held.clone(), seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function pair(inner T, seen Tally) returns Tally where T implements Copyable
		let paired = TPair.create(inner, seen: seen)
		return paired.count()
	end 'pair'
end 'Gen'

type Pair uses U
	typealias UBox = Box with U
	typealias BoxGen = Gen with UBox
	var first as U
	var seen as Tally

	static function create(first U, seen Tally) returns Self where U implements Copyable
		return Self{first: first.clone(), seen: seen}
	end 'create'

	function count() returns Tally
		return self.seen
	end 'count'

	static function keep(boxed BoxGen) returns BoxGen where U implements Copyable
		return boxed.clone()
	end 'keep'
end 'Pair'

type Box uses V
	var item as V

	static function create(item V) returns Self where V implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

type Wrap uses T
	static function sink(seed T, seen Tally) returns Sink where T implements Copyable
		return Gen.create(seed, seen: seen)
	end 'sink'
end 'Wrap'

typealias TallyGen = Gen with Tally

typealias TallyPair = Pair with Tally

typealias TallyWrap = Wrap with Tally

typealias TallyBox = Box with Tally

typealias BoxedGen = Gen with TallyBox

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let held = freeze(Holder.create(TallyWrap.sink(4, seen: 5)))
	print("{held.sink.total()} {TallyGen.pair(4, seen: 6)} {TallyPair.keep(BoxedGen.create(TallyBox.create(4), seen: 8)).total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 6 8
```

<!-- test: generic-conformers-naming-ever-deeper-instances-without-a-freeze-runs -->
The program above with its `freeze` taken away: `Gen` and `Pair` still name each other over ever-deeper arguments, and with no share door to judge, nothing asks which conformers a `Sink` may hold.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

type Gen uses T implements Sink
	typealias TPair = Pair with T
	var held as T
	var seen as Tally

	static function create(held T, seen Tally) returns Self where T implements Copyable
		return Self{held: held.clone(), seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function pair(inner T, seen Tally) returns Tally where T implements Copyable
		let paired = TPair.create(inner, seen: seen)
		return paired.count()
	end 'pair'
end 'Gen'

type Pair uses U
	typealias UBox = Box with U
	typealias BoxGen = Gen with UBox
	var first as U
	var seen as Tally

	static function create(first U, seen Tally) returns Self where U implements Copyable
		return Self{first: first.clone(), seen: seen}
	end 'create'

	function count() returns Tally
		return self.seen
	end 'count'

	static function keep(boxed BoxGen) returns BoxGen where U implements Copyable
		return boxed.clone()
	end 'keep'
end 'Pair'

type Box uses V
	var item as V

	static function create(item V) returns Self where V implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

type Wrap uses T
	static function sink(seed T, seen Tally) returns Sink where T implements Copyable
		return Gen.create(seed, seen: seen)
	end 'sink'
end 'Wrap'

typealias TallyGen = Gen with Tally

typealias TallyPair = Pair with Tally

typealias TallyWrap = Wrap with Tally

typealias TallyBox = Box with Tally

typealias BoxedGen = Gen with TallyBox

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let held = Holder.create(TallyWrap.sink(4, seen: 5))
	print("{held.sink.total()} {TallyGen.pair(4, seen: 6)} {TallyPair.keep(BoxedGen.create(TallyBox.create(4), seen: 8)).total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 6 8
```

<!-- test: freeze-in-a-generic-type-body-at-an-instance-holding-an-interface-over-a-function-value-runs -->
`Froze`'s body is compiled once, and its `freeze` is taken at every instance the program builds: at `Froze with Holder` it freezes a `Cell with Holder`, whose `Shape` is a `Stepper` holding a function value.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape extends Copyable
	function area() returns Tally
end 'Shape'

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Froze uses T where T implements Droppable
	typealias TCell = Cell with T

	static function run(consumes x T) returns Tally where T implements Copyable
		_ = freeze(TCell.create(x).clone())
		return 1
	end 'run'
end 'Froze'

typealias HolderFroze = Froze with Holder

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	print("{HolderFroze.run(Holder.create(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))))}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: freeze-in-a-generic-type-body-at-an-instance-holding-a-function-value-runs -->
At `Froze with Stepper` the compiled-once `freeze` takes a `Cell with Stepper` whose `step` is a function value, with no interface in between.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Froze uses T where T implements Droppable
	typealias TCell = Cell with T

	static function run(consumes x T) returns Tally where T implements Copyable
		_ = freeze(TCell.create(x).clone())
		return 1
	end 'run'
end 'Froze'

typealias StepperFroze = Froze with Stepper

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	print("{StepperFroze.run(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range")))}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: freeze-in-a-generic-type-body-at-two-instances-whose-graphs-walk-runs -->
One compiled-once body freezes a clone of a `Cell with Holder` and of a `Cell with Tally`; `Shape` extends `Copyable`, so a `Holder` that holds one is cloned too.

```maxon
typealias Tally = int(0 to u64.max)

interface Shape extends Copyable
	function area() returns Tally
end 'Shape'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Froze uses T
	typealias TCell = Cell with T

	static function run(consumes x T) returns frozen with TCell where T implements Copyable
		return freeze(TCell.create(x).clone())
	end 'run'
end 'Froze'

typealias HolderFroze = Froze with Holder

typealias TallyFroze = Froze with Tally

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let got = HolderFroze.run(Holder.create(Plain.create()))
	let t = TallyFroze.run(4)
	print("{got.item.shape.area()} {t.item}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 4
```

<!-- test: clone-in-a-generic-type-body-at-two-instances-one-holding-an-interface-runs -->
One compiled-once body clones a `Cell with Holder`, whose `Holder` holds a `Shape` that extends `Copyable`, and a `Cell with Plain`.

```maxon
typealias Tally = int(0 to u64.max)

interface Shape extends Copyable
	function area() returns Tally
end 'Shape'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Froze uses T
	typealias TCell = Cell with T

	static function run(consumes x T) returns TCell where T implements Copyable
		return TCell.create(x).clone()
	end 'run'
end 'Froze'

typealias HolderFroze = Froze with Holder

typealias PlainFroze = Froze with Plain

function main() returns ExitCode
	let got = HolderFroze.run(Holder.create(Plain.create()))
	let t = PlainFroze.run(Plain.create())
	print("{got.item.shape.area()} {t.item.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: freeze-through-a-generic-type-that-calls-another-generic-type-reaches-a-function-value-runs -->
`Outer` builds `Froze` over its own parameter, and `Froze`'s generic body converts a `Gen with T` to `Shape`; the program builds `Outer with Stepper`, so the instance that stands at `Shape` is a `Gen with Stepper` that no `Outer` body names directly, and the frozen `Holder` is read back.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Gen uses T implements Shape where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function area() returns Tally
		return self.seen
	end 'area'
end 'Gen'

type Froze uses T where T implements Droppable
	typealias TGen = Gen with T

	static function run(consumes x T, seen Tally) returns Holder
		return Holder.create(TGen.create(x, seen: seen))
	end 'run'
end 'Froze'

type Outer uses T where T implements Droppable
	typealias TFroze = Froze with T

	static function go(consumes x T) returns Holder
		return TFroze.run(x, seen: 3)
	end 'go'
end 'Outer'

typealias StepOuter = Outer with Stepper

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let f = freeze(StepOuter.go(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: freeze-through-a-generic-type-that-names-another-by-its-bare-name-reaches-a-function-value-runs -->
The same chain with `Outer` calling `Froze.run` by its bare name, so the instance is inferred from the argument rather than spelled.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Gen uses T implements Shape where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function area() returns Tally
		return self.seen
	end 'area'
end 'Gen'

type Froze uses T where T implements Droppable
	typealias TGen = Gen with T

	static function run(consumes x T, seen Tally) returns Holder
		return Holder.create(TGen.create(x, seen: seen))
	end 'run'
end 'Froze'

type Outer uses T where T implements Droppable
	static function go(consumes x T) returns Holder
		return Froze.run(x, seen: 3)
	end 'go'
end 'Outer'

typealias StepOuter = Outer with Stepper

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let f = freeze(StepOuter.go(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: freeze-in-a-generic-type-body-reached-through-another-generic-types-body-runs -->
The `freeze` sits in `Froze`'s generic body and the program reaches `Froze` only through `Outer with Holder`, so the frozen `Cell with Holder` is an instance no entry of the program names.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape extends Copyable
	function area() returns Tally
end 'Shape'

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Froze uses T where T implements Droppable
	typealias TCell = Cell with T

	static function run(consumes x T) returns frozen with TCell where T implements Copyable
		return freeze(TCell.create(x).clone())
	end 'run'
end 'Froze'

type Outer uses T where T implements Droppable
	typealias TFroze = Froze with T
	typealias TCell = Cell with T

	static function go(consumes x T) returns frozen with TCell where T implements Copyable
		return TFroze.run(x)
	end 'go'
end 'Outer'

typealias HolderOuter = Outer with Holder

function main() returns ExitCode
	let d = spawn Door.create()
	d.handle.shutdown()
	d.wait()
	let got = HolderOuter.go(Holder.create(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))))
	print("{got.item.shape.area()} {Plain.create().area()}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: freeze-of-a-generic-conformer-with-swapped-arguments-over-a-finite-cycle-runs -->
`Gen`'s own body widens `Gen with (B, A)` to `Sink`, so the instances a `Sink` may hold cycle between `Gen with (Tally, bool)` and `Gen with (bool, Tally)`; the frozen `Holder` is read back and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Gen uses A, B implements Sink where A implements Droppable, B implements Droppable
	typealias Flip = Gen with (B, A)
	var first as A
	var second as B
	var seen as Tally

	static function create(consumes first A, consumes second B, seen Tally) returns Self
		return Self{first: first, second: second, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function flipped(consumes first A, consumes second B, seen Tally) returns Sink
		return Flip.create(second, second: first, seen: seen)
	end 'flipped'
end 'Gen'

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

typealias Pairing = Gen with (Tally, bool)

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let held = freeze(Holder.create(Pairing.flipped(3, second: true, seen: 7)))
	print("{held.sink.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: freeze-of-a-deeper-instance-whose-fields-do-not-depend-on-the-parameter-runs -->
`Box` freezes a `Box with (Cell with T)`, an instance one level deeper than its receiver, but no field of `Box` holds `T`, so every depth is judged alike; the chain is not refused and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Box uses T
	typealias Deeper = Box with (Cell with T)
	export let seen as Tally
	export var name as String

	static function create(seen Tally) returns Self
		return Self{seen: seen, name: "box"}
	end 'create'

	function deeper() returns frozen with Deeper
		return freeze(Deeper.create(try self.seen + 1 otherwise panic("out of range")))
	end 'deeper'
end 'Box'

typealias TallyBox = Box with Tally

function main() returns ExitCode
	let d = spawn Door.create()
	d.handle.shutdown()
	d.wait()
	let f = TallyBox.create(1).deeper()
	print("{f.seen} {Plain.create().area()} {Stepper.create(function(n Tally) gives n).area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 1
```

<!-- test: freeze-of-ever-deeper-instances-whose-fields-hold-the-growing-parameter-runs -->
`Box` freezes a `Box with (Cell with T)` whose field holds the growing argument; the instance one level deeper is built and read back.

```maxon
typealias Tally = int(0 to u64.max)

type Cell uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

type Box uses T where T implements Copyable
	typealias TCell = Cell with T
	typealias Deeper = Box with (Cell with T)
	export let held as T
	export let seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function deeper() returns frozen with Deeper
		return freeze(Deeper.create(TCell.create(self.held.clone()), seen: try self.seen + 1 otherwise panic("out of range")).clone())
	end 'deeper'
end 'Box'

typealias TextBox = Box with String

function main() returns ExitCode
	let grown = TextBox.create("held text", seen: 1).deeper()
	print("{grown.seen}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-generic-body-widening-its-own-instance-releases-what-it-holds-runs -->
`Gen.sink` widens its own instance to `Sink` inside its generic body; the instance destroys what `Gen with (Tally, String)` holds, so the program leaks nothing.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

type Gen uses A, B implements Sink where A implements Droppable, B implements Droppable
	var first as A
	var second as B
	var seen as Tally

	static function create(consumes first A, consumes second B, seen Tally) returns Self
		return Self{first: first, second: second, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function sink(consumes first A, consumes second B, seen Tally) returns Sink
		return Gen.create(first, second: second, seen: seen)
	end 'sink'
end 'Gen'

typealias TextGen = Gen with (Tally, String)

function main() returns ExitCode
	let sink = TextGen.sink(1, second: "a string long enough to live on the heap for sure", seen: 5)
	print("{sink.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: freeze-of-a-generic-bodys-own-instance-widening-runs -->
`Gen.sink` widens its own instance to `Sink`, and the program freezes a `Holder` holding a `Gen with Tally`.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function total() returns Tally
end 'Sink'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Gen uses T implements Sink where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function sink(consumes held T, seen Tally) returns Sink
		return Gen.create(held, seen: seen)
	end 'sink'
end 'Gen'

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

typealias TallyGen = Gen with Tally

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let held = freeze(Holder.create(TallyGen.sink(4, seen: 5)))
	print("{held.sink.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: freeze-of-a-generic-bodys-own-instance-holding-a-function-value-runs -->
`Gen`'s own body widens its instance to `Sink`, and the program builds it at a `Stepper`, which holds a function value: the frozen `Holder` is read back beside a `Gen with Tally`.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Sink
	function total() returns Tally
end 'Sink'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Gen uses T implements Sink where T implements Droppable
	var held as T
	var seen as Tally

	static function create(consumes held T, seen Tally) returns Self
		return Self{held: held, seen: seen}
	end 'create'

	function total() returns Tally
		return self.seen
	end 'total'

	static function sink(consumes held T, seen Tally) returns Sink
		return Gen.create(held, seen: seen)
	end 'sink'
end 'Gen'

type Holder
	export let sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'
end 'Holder'

typealias StepGen = Gen with Stepper

typealias TallyGen = Gen with Tally

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let held = freeze(Holder.create(StepGen.sink(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range")), seen: 5)))
	print("{held.sink.total()} {TallyGen.sink(4, seen: 6).total()}\n")
	return 0
end 'main'
```
```stdout
5 6
```
```exitcode
0
```

<!-- test: freeze-reaches-a-function-value-through-a-conformer-that-holds-a-stepper-runs -->
`W` holds a `Stepper` in a field and stands at `Shape`, so a frozen `Holder` of one reaches a function value through the conformer; the program reads it back beside a `Plain`.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type W implements Shape
	let s as Stepper

	static function create(consumes s Stepper) returns Self
		return Self{s: s}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'W'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let d = spawn Door.create()
	d.handle.shutdown()
	d.wait()
	let f = freeze(Holder.create(W.create(Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range")))))
	print("{f.shape.area()} {Plain.create().area()}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: clone-in-a-generic-body-of-a-record-that-holds-itself-through-an-array-runs -->
`Node` holds its children as an array of `Node with T`; `Run.copy` clones a tree in a generic body and the program frees both trees.

```maxon
type Node uses T
	typealias TNode = Node with T
	typealias TNodes = Array with TNode
	export let item as T
	export let kids as TNodes

	static function create(item T, kids TNodes) returns Self where T implements Copyable
		return Self{item: item.clone(), kids: kids.clone()}
	end 'create'
end 'Node'

type Run uses T
	typealias TNode = Node with T
	typealias TNodes = Array with TNode

	static function leaf(item T) returns TNode where T implements Copyable
		return TNode.create(item, kids: TNodes.create(0))
	end 'leaf'

	static function tree(root T, child T) returns TNode where T implements Copyable
		var kids = TNodes.create(0)
		kids.push(TNode.create(child, kids: TNodes.create(0)))
		return TNode.create(root, kids: kids)
	end 'tree'

	static function copy(n TNode) returns TNode where T implements Copyable
		return n.clone()
	end 'copy'
end 'Run'

typealias TextRun = Run with String

function main() returns ExitCode
	let original = TextRun.tree("a root string that lives on the heap", child: "a child string that lives on the heap too")
	let copied = TextRun.copy(original)
	print("{copied.item} {copied.kids.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a root string that lives on the heap 1
```


<!-- test: freeze-of-a-conformer-with-an-array-of-function-holders-runs -->
A conformer's `Array with Stepper` field has elements that hold a function value; a `Holder` of the conformer is frozen after a service was spawned, and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape where T implements Droppable
	export let held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

typealias StepperArray = Array with Stepper

type ArrShape implements Shape
	export let all as StepperArray

	static function create(consumes all StepperArray) returns Self
		return Self{all: all}
	end 'create'

	function area() returns Tally
		return 3
	end 'area'
end 'ArrShape'

function pick(which Tally) returns Shape
	let all = StepperArray.create(0)
	return ArrShape.create(all)
end 'pick'

function main() returns ExitCode
	spawnDoor()
	let a = Holder.create(pick(2))
	let b = Holder.create(pick(1))
	let c = freeze(Holder.create(pick(2)))
	print("{a.shape.area()} {b.shape.area()} {c.shape.area()}\n")
	return 0
end 'main'
```
```stdout
3 3 3
```
```exitcode
0
```

<!-- test: freeze-of-a-conformer-with-a-map-of-function-holders-runs -->
A conformer's `Map with (String, Stepper)` field has values that hold a function value; a `Holder` of the conformer is frozen after a service was spawned, and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape where T implements Droppable
	export let held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

typealias StepperMap = Map with (String, Stepper)

type MapShape implements Shape
	export let byName as StepperMap

	static function create(consumes byName StepperMap) returns Self
		return Self{byName: byName}
	end 'create'

	function area() returns Tally
		return 4
	end 'area'
end 'MapShape'

function pick() returns Shape
	return MapShape.create(StepperMap.create())
end 'pick'

function main() returns ExitCode
	spawnDoor()
	let held = freeze(Holder.create(pick()))
	print("{held.shape.area()}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: freeze-of-a-conformer-with-a-list-of-function-holders-runs -->
A conformer's `List with Stepper` field has elements that hold a function value; a `Holder` of the conformer is frozen after a service was spawned, and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape where T implements Droppable
	export let held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

typealias StepperList = List with Stepper

type ListShape implements Shape
	export let steps as StepperList

	static function create(consumes steps StepperList) returns Self
		return Self{steps: steps}
	end 'create'

	function area() returns Tally
		return 5
	end 'area'
end 'ListShape'

function pick() returns Shape
	return ListShape.create(StepperList.create())
end 'pick'

function main() returns ExitCode
	spawnDoor()
	let held = freeze(Holder.create(pick()))
	print("{held.shape.area()}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: freeze-of-a-conformer-with-a-tuple-holding-a-function-holder-runs -->
A conformer's tuple field has an element that holds a function value; a `Holder` of the conformer is frozen after a service was spawned, and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape where T implements Droppable
	export let held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

typealias StepperPair = (Stepper, Plain)

type PairShape implements Shape
	export let pair as StepperPair

	static function create(consumes pair StepperPair) returns Self
		return Self{pair: pair}
	end 'create'

	function area() returns Tally
		return 6
	end 'area'
end 'PairShape'

function pick() returns Shape
	return PairShape.create((stepper(), Plain.create()))
end 'pick'

function main() returns ExitCode
	spawnDoor()
	let held = freeze(Holder.create(pick()))
	print("{held.shape.area()}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: a-generic-permuting-its-parameters-at-an-entry-naming-one-of-them-runs -->
`Swap` hands its arguments to itself in the other order, so it denotes only two instances at any entry; sharing is judged in finite time and the `freeze` runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Plain.create().n + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Swap uses X, Y
	typealias Flipped = Swap with (Y, X)
	typealias WX = Wrap with X

	static function go(x X, y Y, depth Tally) returns Holder where X implements Copyable, Y implements Copyable
		if depth == 0 'done'
			return Holder.create(WX.create(x))
		end 'done'
		return Flipped.go(y, y: x, depth: depth - 1)
	end 'go'
end 'Swap'

typealias Entry = Swap with (Plain, Cell with Plain)

function main() returns ExitCode
	spawnDoor()
	let f = freeze(Entry.go(Plain.create(), y: Cell.create(Plain.create()), depth: 3))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-generic-duplicating-a-parameter-at-an-entry-runs -->
`Dup` passes its second argument in both positions; the instances it denotes stay finite, so the `freeze` runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Dup uses X, Y
	typealias Same = Dup with (Y, Y)
	typealias WX = Wrap with X

	static function go(x X, y Y, depth Tally) returns Holder where X implements Copyable, Y implements Copyable
		if depth == 0 'done'
			return Holder.create(WX.create(x))
		end 'done'
		return Same.go(y, y: y, depth: depth - 1)
	end 'go'
end 'Dup'

typealias Entry = Dup with (Plain, Cell with Plain)

function main() returns ExitCode
	spawnDoor()
	let f = freeze(Entry.go(Plain.create(), y: Cell.create(Plain.create()), depth: 3))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-generic-fixing-one-parameter-and-wrapping-the-other-runs -->
`Fix` keeps its first argument and wraps its second in a `Cell` once; the wrapped argument feeds no parameter the first one depends on, so the instances it denotes are finite and the `freeze` runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

function stepper() returns Stepper
	return Stepper.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
end 'stepper'

function spawnDoor()
	let h = spawn Door.create()
	try h.look(try Holder.create(Wrap.create(Plain.create())).shape.area() + stepper().step(1) otherwise panic("out of range")) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
end 'spawnDoor'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Fix uses X, Y
	typealias Settled = Fix with (X, Cell with X)
	typealias CX = Cell with X
	typealias WY = Wrap with Y

	static function go(x X, y Y, depth Tally) returns Holder where Y implements Copyable, X implements Copyable
		if depth == 0 'done'
			return Holder.create(WY.create(y))
		end 'done'
		return Settled.go(x, y: CX.create(x), depth: depth - 1)
	end 'go'
end 'Fix'

typealias Entry = Fix with (Plain, Plain)

function main() returns ExitCode
	spawnDoor()
	let f = freeze(Entry.go(Plain.create(), y: Plain.create(), depth: 3))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-string-conformer-widened-to-a-share-reached-interface-runs -->
A `String` stands at `Shape` through an extension, and the interface is share-reached; the widening is judged like any conformer's and the program runs.

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

extension String implements Shape
	function area() returns Tally
		return 3
	end 'area'
end 'String'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let held = freeze(Holder.create("a string long enough to be heap allocated, not inline"))
	print("{held.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: descriptor-chain-over-a-parameter-nothing-reads-runs -->
`Tagged` recurses through `Deeper`, which nests `Cell` around its second parameter, and widens `Wrap with T` to `Shape` through its descriptor; nothing reads that second parameter, so the descriptors the recursion needs are one chain and not an unbounded one.

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Plain implements Shape
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Wrap uses T implements Shape
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'

	function area() returns Tally
		return 7
	end 'area'
end 'Wrap'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Tagged uses T, U
	typealias Deeper = Tagged with (T, Cell with U)
	typealias WT = Wrap with T

	static function go(x T, depth Tally) returns Holder where T implements Copyable
		if depth == 0 'done'
			return Holder.create(WT.create(x))
		end 'done'
		return Deeper.go(x, depth: depth - 1)
	end 'go'
end 'Tagged'

typealias Entry = Tagged with (Plain, Tally)

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function main() returns ExitCode
	let h = spawn Door.create()
	let f = freeze(Holder.create(Plain.create()))
	let n = try f.shape.area() + Entry.go(Plain.create(), depth: 3).shape.area() otherwise panic("out of range")
	try h.look(n) otherwise panic("look")
	h.handle.shutdown()
	h.wait()
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8
```

<!-- test: a-generic-function-chain-over-a-parameter-nothing-reads-runs -->
`Chain.count` nests `Cell` around its second parameter at every step, and nothing reads that parameter or the first, so the instances of `count` are one and not an unbounded chain.

```maxon
typealias Tally = int(0 to u64.max)

type Cell uses T
	export let n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Cell'

type Chain uses T, U
	typealias Deeper = Chain with (T, Cell with U)

	static function count(depth Tally) returns Tally
		if depth == 0 'done'
			return 0
		end 'done'
		return try 1 + Deeper.count(depth - 1) otherwise panic("out of range")
	end 'count'
end 'Chain'

typealias Entry = Chain with (Tally, Tally)

function main() returns ExitCode
	print("{Entry.count(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: error.growth-through-a-parameter-read-only-deep-in-the-recursion-is-refused -->
`Chain.go` reads its second parameter only where the recursion ends, through `Reader.size`, which reads its own parameter; the instances of `go` still grow through it without end, and are refused.

```maxon
typealias Tally = int(0 to u64.max)

type Cell uses T
	export let n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Cell'

type Reader uses V
	typealias Mark = Cell with V

	static function size() returns Tally
		return Mark.create().n
	end 'size'
end 'Reader'

type Chain uses T, U
	typealias Deeper = Chain with (T, Cell with U)
	typealias Probe = Reader with U

	static function go(depth Tally) returns Tally
		if depth == 0 'done'
			return Probe.size()
		end 'done'
		return Deeper.go(depth - 1)
	end 'go'
end 'Chain'

typealias Entry = Chain with (Tally, Tally)

function main() returns ExitCode
	print("{Entry.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:28:10: Unsupported: 'Chain.go' is called on an instance of 'Chain' whose type arguments build on the type parameters of 'Chain', and whose methods reach 'Chain' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: a-bare-base-static-that-reads-only-a-bound-position-runs -->
`Holder.weigh` is called through the bare name, which binds `T` by its argument and leaves `U` open; the static reads `T` alone, so the open `U` is no refusal.

```maxon
typealias Tally = int(0 to u64.max)

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

type Holder uses T, U
	static function weigh(x T) returns Tally
		return 4
	end 'weigh'
end 'Holder'

function main() returns ExitCode
	print("{Holder.weigh(Plain.create())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: freeze-door-in-a-generic-body-naming-an-instance-over-an-unread-parameter-runs -->
`Froze` names `Froze with (Phantom with T)`, which nests its own parameter under a type that holds nothing, so the owner instances a freeze door is judged at end after one level.

```maxon
typealias Tally = int(0 to u64.max)

type Plain
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Plain'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function weigh() returns Tally
		return 0
	end 'weigh'
end 'Cell'

type Phantom uses U
	export let n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Phantom'

type Froze uses T
	typealias TCell = Cell with T
	typealias Wider = Froze with (Phantom with T)

	static function run(x T) returns Tally where T implements Copyable
		let f = freeze(TCell.create(x).clone())
		return try 1 + Wider.touch() + f.weigh() otherwise panic("out of range")
	end 'run'

	static function touch() returns Tally
		return 5
	end 'touch'
end 'Froze'

typealias PlainFroze = Froze with Plain

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	print("{PlainFroze.run(Plain.create())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: freeze-reaches-function-values-through-a-tuple-an-instance-and-an-array-of-tuples-runs -->
Three conformers each reach a function value, through a tuple element, through a generic instance's field and through an array of tuples; each is frozen under its own interface and read back.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface I1
	function a1() returns Tally
end 'I1'

interface I2
	function a2() returns Tally
end 'I2'

interface I3
	function a3() returns Tally
end 'I3'

type Stepper
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'
end 'Stepper'

type Box uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias StepperBox = Box with Stepper

typealias Pair = (Tally, Stepper)

typealias Pairs = Array with Pair

typealias PairsArray = Array with Pairs

type TupBag implements I1
	export let p as Pair

	static function create() returns Self
		return Self{p: (1, Stepper.create(function(n Tally) gives n))}
	end 'create'

	function a1() returns Tally
		return self.p.0
	end 'a1'
end 'TupBag'

type BoxBag implements I2
	export let b as StepperBox

	static function create() returns Self
		return Self{b: StepperBox.create(Stepper.create(function(n Tally) gives n))}
	end 'create'

	function a2() returns Tally
		return 2
	end 'a2'
end 'BoxBag'

type DeepBag implements I3
	export let d as PairsArray

	static function create() returns Self
		return Self{d: PairsArray.create(0)}
	end 'create'

	function a3() returns Tally
		return self.d.count() as Tally
	end 'a3'
end 'DeepBag'

type H1
	export let s as I1

	static function create(consumes s I1) returns Self
		return Self{s: s}
	end 'create'
end 'H1'

type H2
	export let s as I2

	static function create(consumes s I2) returns Self
		return Self{s: s}
	end 'create'
end 'H2'

type H3
	export let s as I3

	static function create(consumes s I3) returns Self
		return Self{s: s}
	end 'create'
end 'H3'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function main() returns ExitCode
	let d = spawn Door.create()
	d.handle.shutdown()
	d.wait()
	let f1 = freeze(H1.create(TupBag.create()))
	let f2 = freeze(H2.create(BoxBag.create()))
	let f3 = freeze(H3.create(DeepBag.create()))
	print("{f1.s.a1()} {f2.s.a2()} {f3.s.a3()}\n")
	return 0
end 'main'
```
```stdout
1 2 0
```
```exitcode
0
```

<!-- test: a-conformer-returned-from-one-arm-of-a-match-is-frozen-and-read-back-runs -->
`pick` returns `plain` from one arm and `stepper` from the other; the `Holder` frozen over the second arm's `Stepper`, which holds a function value, is read back.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Plain implements Shape
	export let n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Stepper'

enum Which
	first
	second
end 'Which'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(consumes plain Plain, consumes stepper Stepper, which Which) returns Shape
	return match which 'pickOne'
		first gives plain
		second gives stepper
	end 'pickOne'
end 'pick'

function main() returns ExitCode
	let d = spawn Door.create()
	d.handle.shutdown()
	d.wait()
	let f = freeze(Holder.create(pick(Plain.create(), stepper: Stepper.create(function(n Tally) gives n), which: Which.second)))
	print("{f.shape.area()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.freeze-of-a-record-holding-an-os-handle-names-the-value-given-to-freeze -->
The last owner of a frozen value drops it, so `freeze` takes a `Droppable` value, and the refusal names the value given to `freeze`: the program writes no type argument there.
```maxon
type Config
	export var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'
end 'Config'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let client = try TcpClient.connect("127.0.0.1", port: listener.port(), deadlineMs: 300) otherwise return 2
	let frozen = freeze(Config.create(client))
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/regions-freeze/error.freeze-of-a-record-holding-an-os-handle-names-the-value-given-to-freeze.maxon:13:15: the value given to 'freeze' must be Droppable, but 'Config' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor: a 'TcpClient' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.thaw-of-a-record-that-cannot-be-copied-names-the-value-given-to-thaw -->
`thaw` gives an owned copy of what a frozen value holds, so it takes a `Copyable` value, and the refusal names the value given to `thaw`.
```maxon
typealias Bump = function() returns Count mutates captures

type Config
	export var bump as Bump

	static function create() returns Self
		let count = 0 as Count
		return Self{bump: function() gives bumpOf(count)}
	end 'create'
end 'Config'

function bumpOf(mutates n Count) returns Count
	n = try n + 1 otherwise 0
	return n
end 'bumpOf'

function bumped(c frozen with Config) returns Count
	var own = thaw(c)
	return own.bump()
end 'bumped'

function main() returns ExitCode
	let config = freeze(Config.create())
	print("{bumped(config)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/regions-freeze/error.thaw-of-a-record-that-cannot-be-copied-names-the-value-given-to-thaw.maxon:19:12: the value given to 'thaw' must be Copyable, but 'Config' holds 'Bump' in its field 'bump'; 'Bump' mutates captures, so its closure holds state that only one owner may change: pass it 'mutates' to share its use
```
