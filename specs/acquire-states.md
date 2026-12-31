---
feature: acquire-states
status: experimental
keywords: [return, match, unreachable, dead tail]
category: semantics
---

# What follows a block that returns on every path

## Documentation

A `match` whose arms all return leaves what follows it unreachable: the tail is accepted and never runs.

## Tests

<!-- test: a-match-that-returns-on-every-arm-leaves-a-dead-tail -->
What follows a `match` whose arms all return is unreachable, and `lint` reports the tail (E3229).

```maxon
typealias Tally = int(0 to u64.max)

enum Kind
	small
	large
end 'Kind'

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function kind() returns Kind
		if self.n > 3 then return Kind.large
		return Kind.small
	end 'kind'
end 'Box'

function first() returns Tally
	let box = Box.create(7)
	match box.kind() 'edit'
		small then return 1
		large then return box.n
	end 'edit'
	return 0
end 'first'

function main() returns ExitCode
	print("{first()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3229: specs/acquire-states/a-match-that-returns-on-every-arm-leaves-a-dead-tail.maxon:28:2: unreachable code after the match 'edit', whose every arm leaves
```
