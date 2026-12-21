---
feature: short-circuit-block-lifetime
status: stable
keywords: [refcount, memory, ownership, consume, dominance, uaf, short-circuit]
category: memory-safety
---

# Consumed-Argument Lifetime Across a Dominating Block

## Documentation

A managed value passed as a `consumes` argument belongs to the callee: the caller does not release it again, on the
success path or on the path where the call throws, and cannot read it after the call. A scalar the caller loaded from
the value before the call, such as an `id` field, is a copy: it stays readable after the call, in any block of the
function that follows, however many blocks lie between the call and the use.

These tests run under the suite's leak gate and `--rc-sanitize`: a release of the block after the callee consumed it
shows as a use of a freed object, and a missing release as a leak.

## Tests

<!-- test: consumed-arg-scalar-borrow-survives-throwing-call -->
A `Blk` is handed down a chain of throwing recursive functions, each of which consumes it. The scalar `id` that each
level loads before its call is used after the call returns, in another block of the function: it is a copy, so the
block that the callee drops is never read again. A read of the dropped block would show under `--rc-sanitize`, and the
sum the program checks would be wrong on a plain build once the freed slab was reused.
```maxon
typealias Num = int(0 to 1000)

enum ParseErr implements Error
	bad
end 'ParseErr'

type Blk
	export var id as Num

	static function create(i Num) returns Blk
		return Blk{id: i}
	end 'create'
end 'Blk'

function leaf(consumes block Blk, fail bool) returns Num throws ParseErr
	if fail 'failing'
		throw ParseErr.bad
	end 'failing'
	return block.id
end 'leaf'

function descend(consumes block Blk, depth Num, fail bool) returns Num throws ParseErr
	let id = block.id
	if depth == 0 'bottom'
		return try leaf(block, fail: fail)
	end 'bottom'
	let inner = try descend(block, depth: depth - 1, fail: fail)
	return try inner + id otherwise panic("sum out of range")
end 'descend'

function main() returns ExitCode
	let r = try descend(Blk.create(5), depth: 3, fail: false) otherwise return 3
	if r != 20 'corrupt'
		return 1
	end 'corrupt'
	let failed = try descend(Blk.create(6), depth: 2, fail: true) otherwise 77
	if failed != 77 'notFailed'
		return 2
	end 'notFailed'
	return 0
end 'main'
```
```exitcode
0
```

