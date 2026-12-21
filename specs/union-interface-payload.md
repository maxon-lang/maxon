---
feature: union-interface-payload
status: experimental
keywords: [union, interface, payload, dispatch, conformer]
category: type-system
---

# Union Interface-Typed Payload

## Documentation

A union case may carry a payload of an interface type. An interface value is one word that owns the value it holds, so it
may stand where any value may, a union's payload among them: the case `live(who Speaker)` holds the conformer it was
given, and when the payload is bound in a match arm (`live(who) gives ...`) the binding `who` is an interface value whose
methods dispatch to that conformer.

A payload of a concrete type, including a struct, keeps its type: the binding can be used normally.

## Tests

## Tests

<!-- test: an-interface-held-in-a-union-payload-dispatches-to-its-conformer -->
A union case may carry a payload of an interface type: `live(who Speaker)` holds the conformer it was given, and the binding `who` in a match arm dispatches to that conformer's method, so `speak` returns the volume of `Quiet`, 3.
```maxon
typealias Vol = int(0 to 1000)

interface Speaker
	function volume() returns Vol
end 'Speaker'

type Quiet implements Speaker
	export var tag as Vol

	static function create() returns Quiet
		return Self{tag: 0}
	end 'create'

	function volume() returns Vol
		return 3
	end 'volume'
end 'Quiet'

union Sound
	live(who Speaker)
	silent
end 'Sound'

function speak(s Sound) returns Vol
	return match s 'm'
		live(who) gives who.volume()
		silent gives 0
	end 'm'
end 'speak'

function main() returns ExitCode
	return try speak(Sound.live(Quiet.create())) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: struct-payload-dispatch -->
A union payload of a concrete struct type keeps its type when bound; a field
access on the binding resolves normally.
```maxon
typealias Val = int(0 to 1000)

type Wrapped
	export var n as Val

	static function create(x Val) returns Wrapped
		return Self{n: x}
	end 'create'
end 'Wrapped'

union Holder
	full(w Wrapped)
	empty
end 'Holder'

function get(h Holder) returns Val
	return match h 'm'
		full(w) gives w.n
		empty gives 0
	end 'm'
end 'get'

function main() returns ExitCode
	return try get(Holder.full(Wrapped.create(7))) as ExitCode otherwise panic("get(Holder.full(Wrapped.create(7))) is not an exit code")
end 'main'
```
```exitcode
7
```
