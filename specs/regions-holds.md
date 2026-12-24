---
feature: regions-holds
status: experimental
keywords: [hold, pending operand, constructor, union, send, spawn, async, match subject, ternary]
category: semantics
---

# Pending operands are held

## Documentation

A field read for one operand of a constructor, union literal, send, `spawn` or `async` call survives the operands after
it when it is a clone, whatever those operands do to the field. An operand that is read before a later operand's `mutates`
access begins is a value: a `mutates` argument that overlaps an operand read at the same time is `E3186`, and a ternary's
condition, read first, never overlaps its arms. A `match` subject is held across the arms, so an arm that changes
what it was read from is `E3186`, and a name that moved to another variable is read under that variable only (`E3102`).

## Tests

<!-- test: a-field-read-constructor-argument-survives-a-later-operand-that-replaces-the-field -->
`Pair.build` reads `shelf.items` for the first field and then runs `replace`, which gives the shelf a new array. The array the first field holds is still alive afterwards.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Shelf
	export var items as TallyArray

	static function create() returns Self
		var items = TallyArray.create(0)
		items.push(11)
		items.push(22)
		return Self{items: items}
	end 'create'
end 'Shelf'

type Pair
	export var first as TallyArray
	export let second as Tally

	static function build(mutates shelf Shelf) returns Self
		return Self{first: shelf.items.clone(), second: replace(shelf)}
	end 'build'
end 'Pair'

function replace(mutates shelf Shelf) returns Tally
	var fresh = TallyArray.create(0)
	fresh.push(99)
	shelf.items = fresh
	return 1
end 'replace'

function main() returns ExitCode
	var shelf = Shelf.create()
	let pair = Pair.build(shelf)
	print("{pair.first.count()} {try pair.first.get(0) otherwise 0} {pair.second}\n")
	return 0
end 'main'
```
```stdout
2 11 1
```
```exitcode
0
```

<!-- test: a-field-read-union-argument-survives-a-later-operand-that-replaces-the-field -->
`Parcel.filled` reads `shelf.items` and then runs `replace`; the array in the parcel is still alive.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Shelf
	export var items as TallyArray

	static function create() returns Self
		var items = TallyArray.create(0)
		items.push(11)
		items.push(22)
		return Self{items: items}
	end 'create'
end 'Shelf'

union Parcel
	empty
	filled(items TallyArray, tag Tally)
end 'Parcel'

function replace(mutates shelf Shelf) returns Tally
	var fresh = TallyArray.create(0)
	fresh.push(99)
	shelf.items = fresh
	return 1
end 'replace'

function pack(mutates shelf Shelf) returns Parcel
	return Parcel.filled(shelf.items.clone(), tag: replace(shelf))
end 'pack'

function main() returns ExitCode
	var shelf = Shelf.create()
	let parcel = pack(shelf)
	match parcel 'parcel'
		empty then print("empty\n")
		filled(items, tag) then print("{items.count()} {try items.get(0) otherwise 0} {tag}\n")
	end 'parcel'
	return 0
end 'main'
```
```stdout
2 11 1
```
```exitcode
0
```

<!-- test: a-field-read-send-argument-survives-a-later-operand-that-replaces-the-field -->
`sink.take` is given a clone of `shelf.label` for its first argument and then runs `replace`, which gives the shelf a new label. The text the message carries is still alive when the service reads it.

```maxon
typealias Tally = int(0 to u64.max)

type Shelf
	export var label as String

	static function create(n Tally) returns Self
		return Self{label: "label-{n}"}
	end 'create'
end 'Shelf'

service Sink has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(label String, tag Tally) returns Tally
		return try (label.count() as Tally) + tag otherwise panic("out of range")
	end 'take'
end 'Sink'

function replace(mutates shelf Shelf) returns Tally
	shelf.label = "x"
	return 1
end 'replace'

function main() returns ExitCode
	var shelf = Shelf.create(1)
	let sink = spawn Sink.create()
	let n = try await sink.take(shelf.label.clone(), tag: replace(shelf)) otherwise 0
	print("{n}\n")
	sink.stop()
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: a-field-read-spawn-argument-survives-a-later-operand-that-replaces-the-field -->
`spawn Holder.create` is given a clone of `shelf.label` for the factory and then runs `replace`; the text the factory keeps is still alive.

```maxon
typealias Tally = int(0 to u64.max)

type Shelf
	export var label as String

	static function create(n Tally) returns Self
		return Self{label: "label-{n}"}
	end 'create'
end 'Shelf'

service Holder has stopPolicy Drain
	var label as String
	var tag as Tally

	static function create(consumes label String, tag Tally) returns Self
		return Self{label: label, tag: tag}
	end 'create'

	export function total() returns Tally
		return try (self.label.count() as Tally) + self.tag otherwise panic("out of range")
	end 'total'
end 'Holder'

function replace(mutates shelf Shelf) returns Tally
	shelf.label = "x"
	return 1
end 'replace'

function main() returns ExitCode
	var shelf = Shelf.create(1)
	let holder = spawn Holder.create(shelf.label.clone(), tag: replace(shelf))
	let n = try await holder.total() otherwise 0
	print("{n}\n")
	holder.stop()
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: a-field-read-async-argument-survives-a-later-operand-that-replaces-the-field -->
`async total` is given a clone of `shelf.items` for its first argument and then runs `replace`; the array the coroutine receives is still alive.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Shelf
	export var items as TallyArray

	static function create() returns Self
		var items = TallyArray.create(0)
		items.push(11)
		items.push(22)
		return Self{items: items}
	end 'create'
end 'Shelf'

function replace(mutates shelf Shelf) returns Tally
	var fresh = TallyArray.create(0)
	fresh.push(99)
	shelf.items = fresh
	return 1
end 'replace'

function total(items TallyArray, tag Tally) returns Tally
	sleep(1)
	return try (items.count() as Tally) + tag otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var shelf = Shelf.create()
	let later = async total(shelf.items.clone(), tag: replace(shelf))
	let n = await later
	print("{n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-match-subject-is-held-while-an-arm-hands-its-holder-to-a-mutates-parameter -->
The arm binds `items` out of `holder.slot` and then hands `holder` to a `mutates` parameter that writes `holder.slot` while `items` is still read, so the subject is held for the whole match and the call is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

union Slot
	empty
	filled(items TallyArray)
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		var items = TallyArray.create(0)
		items.push(11)
		items.push(22)
		return Self{slot: Slot.filled(items)}
	end 'create'
end 'Holder'

function readAfterReplacing(mutates holder Holder, items TallyArray)
	holder.slot = Slot.empty
	var other = TallyArray.create(0)
	other.push(7)
	other.push(8)
	other.push(9)
	print("{items.count()} {try items.get(0) otherwise 0}\n")
end 'readAfterReplacing'

function main() returns ExitCode
	var holder = Holder.create()
	match holder.slot 'slot'
		empty then print("empty\n")
		filled(items) then readAfterReplacing(holder, items: items)
	end 'slot'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-holds/a-match-subject-is-held-while-an-arm-hands-its-holder-to-a-mutates-parameter.maxon:35:41: 'holder' is borrowed by a binding of an enclosing match on 'holder.slot'; match on a copy: 'holder.slot.clone()', or change it after the match
```

<!-- test: a-local-read-by-one-operand-and-written-by-a-reference-cell-in-the-same-statement-is-refused -->
`label` is read for the first operand and passed to a `mutates` parameter for the second, so the call holds it and the write is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Pair
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'Pair'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let pair = Pair.build(label, second: put(label))
	print("{pair.first} {pair.second}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-holds/a-local-read-by-one-operand-and-written-by-a-reference-cell-in-the-same-statement-is-refused.maxon:20:43: 'label' is borrowed by the argument 'label', which the enclosing call holds while this runs; pass a copy: 'label.clone()', or compute this first into a variable
```

<!-- test: a-local-read-by-a-later-operand-after-a-reference-cell-write-is-accepted -->
The second operand is evaluated after `put` has written `label`, so it reads the new value and nothing was held.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	print("{put(label)} {label}\n")
	return 0
end 'main'
```
```stdout
1 replaced
```
```exitcode
0
```

<!-- test: a-ternary-condition-reads-the-local-before-the-arm-passing-it-mutates-writes-it -->
The condition of `a if c else b` is evaluated before `a`, so `label` is read for `c` and then written by `put` in `a`: the condition saw the value before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function longer(text String) returns bool
	return text.byteLength() > 3
end 'longer'

function main() returns ExitCode
	var label = "original"
	let result = put(label) if longer(label) else 0
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
1 replaced
```
```exitcode
0
```

<!-- test: a-field-path-handed-by-reference-and-read-by-another-operand-is-refused -->
`h.f` is read for the first operand and passed to a `mutates` parameter for the second, so the call holds it and the write is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

type Pair
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'Pair'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	let pair = Pair.build(h.f, second: put(h.f))
	print("{pair.first} {pair.second}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/regions-holds/a-field-path-handed-by-reference-and-read-by-another-operand-is-refused.maxon:28:43: 'h.f' is borrowed by the argument 'h.f', which the enclosing call holds while this runs; pass a copy: 'h.f.clone()', or compute this first into a variable
```

<!-- test: a-name-in-the-else-arm-of-a-ternary-is-not-read-before-the-call-arm -->
`put(label) if flag else label.byteLength()`: the condition is `flag`, and the `else` arm is not evaluated with the call arm, so `label` is read by nothing pending when `put` writes it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let flag = label.byteLength() > 100
	let result = put(label) if not flag else label.byteLength() as Tally
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
1 replaced
```
```exitcode
0
```

<!-- test: a-let-alias-of-the-holder-moves-it-so-no-operand-reads-the-cell-under-two-names -->
`let g = h` moves `h` into `g`, so the cell cannot be read under another name: the first operand's read of `h` is a use after the move.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

type Pair
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'Pair'

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var h = Holder.create()
	var g = h
	let pair = Pair.build(h.f, second: put(g.f))
	print("{pair.first} {pair.second}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-holds/a-let-alias-of-the-holder-moves-it-so-no-operand-reads-the-cell-under-two-names.maxon:29:24: use of moved value 'h': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-nested-ternary-in-the-else-arm-is-not-read-before-the-call-arm -->
The `else` arm, nested ternary and all, is not evaluated with the call arm, so the condition inside it does not read `label` while `put` writes it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let flag = label.byteLength() > 100
	let result = put(label) if flag else (7 as Tally if label.byteLength() > 3 else 8 as Tally)
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
7 original
```
```exitcode
0
```

<!-- test: a-closure-parameter-spelled-like-the-cell-is-not-the-cell -->
The closure's own `label` is its parameter, not the local `label` that `put` writes, so no other operand reads the cell.

```maxon
typealias Tally = int(0 to u64.max)

typealias Sizer = function(String) returns Tally

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function apply(sizer Sizer, text String) returns Tally
	return sizer(text)
end 'apply'

function both(first Tally, second Tally) returns Tally
	return try first + second otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	var label = "original"
	let total = both(apply(function(label String) gives label.byteLength() as Tally, text: "ab"), second: put(label))
	print("{total} {label}\n")
	return 0
end 'main'
```
```stdout
3 replaced
```
```exitcode
0
```

<!-- test: a-ternary-in-a-later-operand-is-not-read-before-the-call -->
The ternary is the second operand, evaluated after `put(label)` has run, so its condition reads `label` after the write and not under it.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

type Pair
	export var first as Tally
	export var second as Tally

	static function build(first Tally, second Tally) returns Self
		return Self{first: first, second: second}
	end 'build'
end 'Pair'

function main() returns ExitCode
	var label = "original"
	let pair = Pair.build(put(label), second: (7 as Tally if label.byteLength() > 3 else 8 as Tally))
	print("{pair.first} {pair.second}\n")
	return 0
end 'main'
```
```stdout
1 7
```
```exitcode
0
```

<!-- test: a-var-alias-of-a-field-of-the-holder-moves-the-field-so-no-operand-reads-it-under-two-names -->
`var g = h.a` moves the record `h.a` into `g`, so `h.a.b` cannot be read under its own name for the first operand while `g.b` is written by the second: the read of `h.a.b` is a use after the move.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

type Inner
	export var b as String

	static function create() returns Self
		return Self{b: "original"}
	end 'create'
end 'Inner'

type Outer
	export var a as Inner

	static function create() returns Self
		return Self{a: Inner.create()}
	end 'create'
end 'Outer'

type Pair
	export var first as String
	export var second as Tally

	static function build(first String, second Tally) returns Self
		return Self{first: first.clone(), second: second}
	end 'build'
end 'Pair'

function main() returns ExitCode
	var h = Outer.create()
	var g = h.a
	let pair = Pair.build(h.a.b, second: put(g.b))
	print("{pair.first} {pair.second}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:28: 'h.a.b' overlaps 'h.a', which was moved into variable 'g' at line 36; assign 'h.a' again before using it
```

<!-- test: a-ternary-condition-wrapping-a-group-that-holds-the-call-reads-the-local-first -->
`sum(put(label), b: 1) if label.byteLength() > 3 else 0` evaluates the condition first, so `label` is read before `put` writes it, whatever group the call sits in.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let result = sum(put(label), b: 1) if label.byteLength() > 3 else 0
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
2 replaced
```
```exitcode
0
```

<!-- test: a-ternary-condition-wrapping-two-groups-that-hold-the-call-reads-the-local-first -->
The ternary wraps the outer `sum`, two groups above `put(label)`, and its condition still reads `label` before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let result = sum(1, b: sum(put(label), b: 2)) if label.byteLength() > 3 else 0
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
4 replaced
```
```exitcode
0
```

<!-- test: a-ternary-condition-wrapping-an-array-literal-that-holds-the-call-reads-the-local-first -->
The ternary wraps the array literal that holds `put(label)`, and its condition reads `label` before the write.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function main() returns ExitCode
	var label = "original"
	let result = [put(label), 1 as Tally] if label.byteLength() > 3 else [0 as Tally, 1 as Tally]
	print("{result.count()} {label}\n")
	return 0
end 'main'
```
```stdout
2 replaced
```
```exitcode
0
```

<!-- test: a-ternary-that-is-a-later-operand-of-the-group-holding-the-call-reads-after-the-write -->
The ternary is the second operand of `sum`, so its condition reads `label` after `put(label)` has run, and it is accepted.

```maxon
typealias Tally = int(0 to u64.max)

function put(mutates text String) returns Tally
	text = "replaced"
	return 1
end 'put'

function sum(a Tally, b Tally) returns Tally
	return try a + b otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	var label = "original"
	let result = sum(put(label), b: 7 if label.byteLength() > 3 else 8)
	print("{result} {label}\n")
	return 0
end 'main'
```
```stdout
8 replaced
```
```exitcode
0
```
