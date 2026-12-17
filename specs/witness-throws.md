---
feature: witness-throws
status: stable
keywords: [where, constraints, type-parameters, generics, interfaces, witness, throws, try]
category: type-system
---

# Throwing Witness Dispatch

## Documentation

An interface method may declare a `throws` clause. Dispatched through a witness table — the only route a
constrained type parameter has to its interface (`type Box uses T where T is Digest`) — a throwing method
uses the SAME dual-register error ABI a direct throwing call uses: the primary value in the result register
and the error flag in the error register. The call site must be written with `try`, exactly as a direct
throwing call must be; a bare `self.item.digest()` on a throwing interface method is E3057, and a `try` on a
NON-throwing one is E3055.

Conformance validates the throws relation in BOTH directions:

- an interface method that declares `throws E` requires its implementation to declare a throws clause
  (E3016) — otherwise a `try` at the dispatch would branch on a flag register the callee never wrote;
- an interface method that declares NO throws clause requires its implementation to declare none either
  (E3016) — otherwise the witness dispatch, correctly emitted as a non-throwing call, would silently drop
  the error the implementation raises;
- an implementation that throws must throw the SAME error type the interface method declares (E3016) —
  the `try` at the dispatch has no callee to ask, so it types its caught error off the INTERFACE, and a
  differing implementation type has its ordinals decoded as the interface's (a scalar under a boxed clause
  is dereferenced as a box pointer).

The last rule has ONE exemption: a requirement whose `throws` names an INTERFACE — `throws Error` — declares
no case, so the `try` at the dispatch binds an opaque scalar with no ordinal to get wrong, and an
implementation may NARROW it to its own concrete error type. It is one-directional (a concrete requirement
still demands its own name), and it reaches only a payload-free error, because a boxed union's flag is a heap
box pointer the scalar catch would decode as an ordinal. Those cases live in `interface-conformance.md`.

## Tests

<!-- test: witness-throws.propagate-through-witness -->
The throw is taken through the witness: `Point.digest` throws, `Box.itemDigest` propagates it with a bare
`try`, and `main`'s `otherwise` yields 55. A dropped error flag would return the impl's throw-path primary
(0) instead.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code throws DigestError
		return try self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(3)
	let b = PointBox.create(p)
	let v = try b.itemDigest() otherwise 55
	return try v as ExitCode otherwise panic("v is not an exit code")
end 'main'
```
```exitcode
55
```

<!-- test: witness-throws.success-edge-through-witness -->
The SAME program with a value that does not throw — the success edge of the throwing witness dispatch must
still carry the real result (42), so a fix to the error edge cannot be bought by breaking this one.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code throws DigestError
		return try self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(42)
	let b = PointBox.create(p)
	let v = try b.itemDigest() otherwise 55
	return try v as ExitCode otherwise panic("v is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: witness-throws.try-binding-inside-generic-body -->
The `try`-BOUND spelling inside the shared generic body — `let d = try self.item.digest()`. A `try` target
reached through a `self.<field>.<method>()` chain whose field is a type parameter must resolve to the witness
dispatch, not to a further field access.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code throws DigestError
		let d = try self.item.digest()
		return try d + 1 otherwise panic("out of range")
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let good = PointBox.create(Point.create(20))
	let bad = PointBox.create(Point.create(3))
	let a = try good.itemDigest() otherwise 0
	let b = try bad.itemDigest() otherwise 2
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
23
```

<!-- test: witness-throws.otherwise-inside-generic-body -->
The generic body CATCHES rather than propagates: `try self.item.digest() otherwise 9` inside the shared body,
so the whole error edge of the witness dispatch is confined to `Box.itemDigest`, which cannot itself throw.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return try self.item.digest() otherwise 9
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let good = PointBox.create(Point.create(30))
	let bad = PointBox.create(Point.create(3))
	return try (good.itemDigest() + bad.itemDigest()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
39
```

<!-- test: witness-throws.managed-result-both-edges -->
A MANAGED (`String`) witness result on both edges. The success edge owns its `+1` and drops it once at scope
exit; the error edge leaves the result register NULL and must not decref it. A leak or a double free of the
returned String is exit 101, not a wrong answer.
```maxon
typealias Count = int(0 to 1000)

enum NameError implements Error
	blank
end 'NameError'

interface Namer
	function name() returns String throws NameError
end 'Namer'

type Point implements Namer
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'

	function name() returns String throws NameError
		if self.x < 10 'small'
			throw NameError.blank
		end 'small'
		return "point"
	end 'name'
end 'Point'

type Box uses T where T implements Namer
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemNameLength() returns Count throws NameError
		let n = try self.item.name()
		return try n.byteLength() as Count otherwise panic("out of range")
	end 'itemNameLength'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let good = PointBox.create(Point.create(42))
	let bad = PointBox.create(Point.create(3))
	let a = try good.itemNameLength() otherwise 0
	let b = try bad.itemNameLength() otherwise 1
	return try (a + b) as ExitCode otherwise panic("a + b is not an exit code")
end 'main'
```
```exitcode
6
```

<!-- test: witness-throws.boxed-error-caught-at-witness-edge -->
A PAYLOAD-CARRYING (heap-boxed) union error caught at the witness dispatch's own error edge, inside the
shared generic body. The box is handed to the caller owned, so the `(e)` binding must release it exactly
once — a leak or a double free is exit 101.
```maxon
typealias Code = int(0 to u32.max)

union CheckError implements Error
	tooSmall(limit Code)
end 'CheckError'

interface Checked
	function check() returns Code throws CheckError
end 'Checked'

type Point implements Checked
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function check() returns Code throws CheckError
		if self.x < 10 'small'
			throw CheckError.tooSmall(7)
		end 'small'
		return self.x
	end 'check'
end 'Point'

type Box uses T where T implements Checked
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemCheck() returns Code
		var out = 1 as Code
		try self.item.check() otherwise (e) 'caught'
			match e 'k'
				tooSmall(limit) then out = try limit + 1 otherwise panic("out of range")
			end 'k'
		end 'caught'
		return out
	end 'itemCheck'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return try b.itemCheck() as ExitCode otherwise panic("b.itemCheck() is not an exit code")
end 'main'
```
```exitcode
8
```

<!-- test: witness-throws.error.impl-must-throw -->
An interface method that declares `throws E` requires its implementation to declare a throws clause: a
non-throwing implementation would leave the `try` at the witness dispatch branching on a flag register the
callee never wrote (E3016).
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/witness-throws/witness-throws.error.impl-must-throw.maxon:12:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns Code (expected digest() returns Code throws DigestError)
```

<!-- test: witness-throws.error.impl-may-not-throw-beyond-interface -->
An interface method that declares NO throws clause requires its implementation to declare none either: the
witness dispatch is emitted as a NON-throwing call, so an implementation that throws would return through the
dual-register error ABI while every caller read only the primary register — silently dropping the error
(E3016).
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/witness-throws/witness-throws.error.impl-may-not-throw-beyond-interface.maxon:12:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns Code throws DigestError (expected digest() returns Code)
```

<!-- test: witness-throws.error.impl-throws-a-different-type -->
An implementation may not throw a DIFFERENT error type than the interface method declares (E3016).
A MONOMORPHIZING compiler could accept it: a `try` there is typed off the callee's own clause,
so the caught error is whatever the impl actually threw. The compiler dictionary-passes, so the `try` at the dispatch
has no callee to ask and types its `(e)` binding off the INTERFACE — this program, accepted, caught
`OtherError.one` as `DigestError.beta` and returned 72.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	alpha
	beta
	gamma
end 'DigestError'

enum OtherError implements Error
	zero
	one
end 'OtherError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws OtherError
		if self.x < 10 'small'
			throw OtherError.one
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/witness-throws/witness-throws.error.impl-throws-a-different-type.maxon:19:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns Code throws OtherError (expected digest() returns Code throws DigestError)
```

<!-- test: witness-throws.error.impl-throws-scalar-where-interface-boxes -->
The same rule, at the severity that makes it a memory-safety obligation rather than a wrong answer: the
interface declares a BOXED (payload-bearing) union and the implementation throws a SCALAR enum. The `try` types
its caught error off the interface, so the flag — an ordinal — is dereferenced as a box pointer. Accepted, this
program SEGFAULTED.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
	plain
end 'BoxedError'

enum ScalarError implements Error
	oops
end 'ScalarError'

interface Digest
	function digest() returns Code throws BoxedError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws ScalarError
		if self.x < 10 'small'
			throw ScalarError.oops
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/witness-throws/witness-throws.error.impl-throws-scalar-where-interface-boxes.maxon:17:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns Code throws ScalarError (expected digest() returns Code throws BoxedError)
```

<!-- test: witness-throws.error.bare-dispatch-needs-try -->
A throwing interface method dispatched through a witness WITHOUT `try` is E3057, exactly as a bare throwing
direct call is — the flag would be dropped and the impl's throw-path primary returned as a real answer.
```maxon
typealias Code = int(0 to u32.max)

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest(strict bool) returns Code throws DigestError
		if strict 'strict'
			throw DigestError.tooSmall
		end 'strict'
		let code = self.item.digest()
		return try code as ExitCode otherwise panic("code is not an exit code")
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return try ((try b.itemDigest(false) otherwise 55)) as ExitCode otherwise panic("(try b.itemDigest(false) otherwise 55) is not an exit code")
end 'main'

enum DigestError implements Error
	tooSmall
end 'DigestError'
```
```maxoncstderr
error E3057: specs/witness-throws/witness-throws.error.bare-dispatch-needs-try.maxon:34:24: throwing function requires try: 'digest'
```

<!-- test: witness-throws.error.try-on-nonthrowing-witness -->
<!-- skip: language difference: a try that covers nothing that can fail is E3944 whatever it covers (a call that does not throw, a try block, an operation or an access the range analysis proves), where maxon names two of those with E3055 and E3083 (docs/DIFFERENCES.md: A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count) -->
A `try` on a NON-throwing interface method is E3055, exactly as a `try` on a non-throwing direct call is —
the desugar would branch on an error-flag register the callee never wrote.
```maxon
typealias Code = int(0 to u32.max)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function itemDigest() returns Code
		return try self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return b.itemDigest() as ExitCode
end 'main'
```
```maxoncstderr
error E3055: <fragment>:24:10: try requires a throwing function: 'digest' does not throw'
```

<!-- test: witness-throws.error.propagate-from-non-throwing-generic-body -->
A bare `try` on a throwing witness dispatch inside a generic method that declares no `throws` has nowhere to
re-publish the flag, exactly as the direct-call form does not (`error.propagate-from-non-throwing-function`) —
one rule, one place, reported through the same `checkPropagateType`. Accepted, this program exited 0 where the
answer is the error path.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return try self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return try b.itemDigest() as ExitCode otherwise panic("b.itemDigest() is not an exit code")
end 'main'
```
```maxoncstderr
error E3059: specs/witness-throws/witness-throws.error.propagate-from-non-throwing-generic-body.maxon:35:10: a 'try' without 'otherwise' passes a failure to the caller, but 'itemDigest' does not throw: give 'otherwise' what to do, or declare 'itemDigest' 'throws' the error
```
