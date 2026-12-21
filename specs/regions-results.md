---
feature: regions-results
status: experimental
keywords: [result, mixed return, frozen, consumes, call result]
category: semantics
---

# A call result has the type its function declares

## Documentation

A call's result has the type its function declares, whatever its arguments are. A parameter a function takes `consumes` moves
into the function, and when the function returns it the result is the one owner of that value, so it is writable. A frozen
argument beside it gives no frozen result, and a result that is not `frozen with` is refused where a `frozen with` parameter
is declared, whatever the arguments it was computed from (`E3005`).

## Tests

<!-- test: a-mixed-return-given-frozen-data-is-read -->
Reading a mixed return's result needs no more than read access, so a frozen argument is accepted.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box, fresh bool) returns Box
	if fresh 'makeOne'
		return Box.create(0)
	end 'makeOne'
	return p.clone()
end 'pick'

function main() returns ExitCode
	let frozen = freeze(Box.create(4))
	let seen = pick(frozen, fresh: false)
	print("{seen.n}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-mixed-return-of-a-consumed-argument-is-written-through-the-result -->
`pick` takes its parameter `consumes` and returns it on one path and a fresh box on the other. The result is a box of its own on either path, so a write through it is read back from it.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes p Box, fresh bool) returns Box
	if fresh 'makeOne'
		return Box.create(0)
	end 'makeOne'
	return p
end 'pick'

function main() returns ExitCode
	let row = Box.create(1)
	var moved = pick(row, fresh: false)
	moved.n = 9
	print("{moved.n}\n")
	return 0
end 'main'
```
```stdout
9
```
```exitcode
0
```

<!-- test: a-result-from-a-consumed-argument-is-writable-beside-a-frozen-one -->
`second` returns only `q`, so the frozen first argument plays no part: the result is the box that moved in as `q`, owned and writable, and `p` is only read.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function second(p frozen with Box, consumes q Box) returns Box
	print("{p.n}\n")
	return q
end 'second'

function main() returns ExitCode
	let frozen = freeze(Box.create(4))
	let row = Box.create(1)
	var r = second(frozen, q: row)
	r.n = 7
	print("{r.n}\n")
	return 0
end 'main'
```
```stdout
4
7
```
```exitcode
0
```

<!-- test: a-result-sourced-from-the-callers-own-parameter-is-refused-where-frozen-is-required -->
`viaParam` hands `pick`'s result, which has the type `Box` whatever `pick` was given, to `take`, which declares `frozen with Box`: it is refused at that argument.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes p Box, fresh bool) returns Box
	if fresh 'makeOne'
		return Box.create(0)
	end 'makeOne'
	return p
end 'pick'

function take(item frozen with Box) returns Tally
	return item.n
end 'take'

function viaParam(consumes p Box) returns Tally
	return take(pick(p, fresh: false))
end 'viaParam'

function main() returns ExitCode
	let row = Box.create(3)
	print("{viaParam(row)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:9: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```
