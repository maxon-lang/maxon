---
feature: witness-throws
status: stable
keywords: [where, constraints, type-parameters, generics, interfaces, witness, throws, try]
category: type-system
---

# Throwing Witness Dispatch

## Documentation

An interface method may declare a `throws` clause. A constrained type parameter reaches its interface only through
the bound (`type Box uses T where T implements Digest`), and a throwing method called through the bound behaves as a
direct throwing call does. The call site must be written with `try`, exactly as a direct throwing call must be; a bare
`self.item.digest()` on a throwing interface method is E3057, and a `try` on a non-throwing one is E3944.

Conformance validates the throws relation in both directions:

- an interface method that declares `throws E` requires its implementation to declare a throws clause (E3016);
- an interface method that declares no throws clause requires its implementation to declare none either (E3016), so a
  call through the bound never drops an error the implementation raises;
- an implementation that throws must throw the same error type the interface method declares (E3016), because the
  `try` at the call types its caught error off the interface.

## Tests

## Tests

<!-- test: witness-throws.propagate-through-witness -->
The throw is taken through the bound: `Point.digest` throws, `Box.itemDigest` propagates it with a bare `try`, and `main`'s `otherwise` yields 55.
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
The same program with a value that does not throw: the call through the bound still gives the real result, 42.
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
The `try`-bound spelling inside the shared generic body, `let d = try self.item.digest()`: a `try` on a call reached through a `self.<field>.<method>()` chain whose field is a type parameter calls the bound's method.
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
The generic body catches rather than propagates: `try self.item.digest() otherwise 9` inside the shared body, so the error is confined to `Box.itemDigest`, which cannot itself throw.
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
A `String` result through the bound on both outcomes. A value that is returned is dropped once at scope exit, and a call that throws leaves nothing to drop: a leak or a double free of the returned String is exit 101, not a wrong answer.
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
A payload-carrying union error thrown through the bound and caught inside the shared generic body. The error is handed to the caller owned, so the `(e)` binding releases it exactly once: a leak or a double free is exit 101.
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
An interface method that declares `throws E` requires its implementation to declare a throws clause (E3016): a non-throwing implementation would leave the `try` at the call through the bound with nothing to catch.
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
An interface method that declares no throws clause requires its implementation to declare none either (E3016): a call through the bound is not a throwing call, so an implementation that throws would have its error dropped.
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
An implementation may not throw a different error type than the interface method declares (E3016): a `try` at the call through the bound types its `(e)` binding off the interface, so a differing implementation type would be caught as the interface's.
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
The same rule where the difference matters most: the interface declares a payload-bearing union and the implementation throws a plain enum. The `try` types its caught error off the interface, so the two would be read as different representations (E3016).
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
A throwing interface method called through the bound without `try` is E3057, exactly as a bare throwing direct call is.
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
A `try` on a non-throwing interface method is E3944, exactly as a `try` on a non-throwing direct call is: it handles a failure that never happens, and the message names the fix, to remove the `try` and its handler.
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

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function itemDigest() returns Code
		return try self.item.digest() otherwise panic("out of range")
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return try b.itemDigest() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3944: <fragment>:28:10: 'self.item.digest()' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: witness-throws.error.propagate-from-non-throwing-generic-body -->
A bare `try` on a throwing call through the bound, inside a generic method that declares no `throws`, has nowhere to pass the failure, exactly as the direct-call form does (`error.propagate-from-non-throwing-function`): E3059.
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
