---
feature: namespaces
status: stable
keywords: [namespace, organization, scope, export]
category: organization
---

# Namespaces

## Documentation

A namespace is a module: the directory a file sits in. The files of one directory declare their top-level names into one namespace, and another module's names are always written qualified by its path.

### File-Based Namespaces

The module of a file is determined by its directory:
- `math.maxon` in the project root → the root module, whose names another module writes `export.name` (`export.add`, `export.Score`)
- `utils/helpers.maxon` → module `utils`, whose names another module writes `utils.name`
- `net/http/parse.maxon` → module `net.http`, written `net.http.parse()`

A namespace declares each top-level name once, whatever the name's kind or visibility, and a bare name
resolves to the reading file's own namespace before any other (`top-level-name-scope.md`).

### Visibility

A declaration with no mark belongs to its module alone. `export` makes it visible to the tree rooted at the module's parent,
and `public` to every module:

```maxon
export typealias Score = int(i64.min to i64.max)

export function public_add(a Score, b Score) returns Score
	return try a + b otherwise panic("out of range")
end 'public_add'

function private_helper(x Score) returns Score
	return try x * 2 otherwise panic("out of range")
end 'private_helper'

function main() returns ExitCode
	return try public_add(1, b: private_helper(3)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
`public_add` can be called from the other directories of the tree its module's parent roots. `private_helper` is unmarked,
and no other module calls it.

### Example

File: `math/operations.maxon`

```maxon
typealias Score = int(i64.min to i64.max)

function add(a Score, b Score) returns Score
	return try a + b otherwise panic("out of range")
end 'add'

function multiply(x Score, y Score) returns Score
	return try x * y otherwise panic("out of range")
end 'multiply'

function main() returns ExitCode
	return try add(3, b: 4) as ExitCode otherwise panic("out of range") // Called from within same file
end 'main'
```
```exitcode
7
```


## Tests

<!-- test: basic-namespace -->
```maxon

typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try add(10, b: 20) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```


<!-- test: multiple-functions -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function triple(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	return try double(5) + triple(4) otherwise panic("out of range")
end 'main'
```
```exitcode
22
```


<!-- test: nested-calls-in-namespace -->
```maxon

typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function sum_three(a Integer, b Integer, c Integer) returns Integer
	return add(add(a, b: b), b: c)
end 'sum_three'

function main() returns ExitCode
	return try sum_three(1, b: 2, c: 3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```


<!-- test: cross-file-bare-name-resolves -->
A bare call from `app/main.maxon` finds an exported function in a sibling directory `utils/helper.maxon` via cross-file resolution.
```maxon
// --- file: utils/helper.maxon
export typealias Integer = int(i64.min to i64.max)

export function bareHelper() returns Integer
	return 42
end 'bareHelper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try utils.bareHelper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: cross-file-qualified-name-resolves -->
A qualified call `utils.helper()` from `app/main.maxon` resolves to the function declared in `utils/helper.maxon`. The directory name is the module namespace.
```maxon
// --- file: utils/helper.maxon
export typealias Integer = int(i64.min to i64.max)

export function qualifiedHelper() returns Integer
	return 42
end 'qualifiedHelper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try utils.qualifiedHelper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: same-directory-bare-name-sees-sibling -->
Two files in the same directory `utils/` share a namespace. A function in `utils/b.maxon` calls a function in `utils/a.maxon` with no qualifier because they belong to the same directory. The producer is unmarked, so it is visible across files inside the `utils/` subtree but not to callers outside it; the consumer (`export`ed) is the only entry point from `app/main.maxon`.
```maxon
// --- file: utils/a.maxon
function siblingProducer() returns Integer
	return 21
end 'siblingProducer'

// --- file: utils/b.maxon
export typealias Integer = int(i64.min to i64.max)

export function siblingConsumer() returns Integer
	return try siblingProducer() + siblingProducer() otherwise panic("out of range")
end 'siblingConsumer'

// --- file: app/main.maxon
function main() returns ExitCode
	return try utils.siblingConsumer() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: multi-segment-namespace-resolves -->
A `public` function declared in a nested user directory `lib/inner/leaf.maxon` is reachable from a module outside its tree via its full multi-segment qualified name `lib.inner.deepHelper`: the chain of directory names, then the function.
```maxon
// --- file: lib/inner/leaf.maxon
public typealias Code = int(0 to 125)

public function deepHelper() returns Code
	return 42
end 'deepHelper'

// --- file: app/main.maxon
function main() returns ExitCode
	return lib.inner.deepHelper()
end 'main'
```
```exitcode
42
```


<!-- test: error.cross-file-bare-name-of-two-modules-names-both -->
When two different directories both export a function with the same bare name, a third file's unqualified call finds neither: another module's names are always qualified by its path. E3004 names both candidates, so the user qualifies the call with the directory namespace of the one meant.
```maxon
// --- file: alpha/dup.maxon
export typealias Integer = int(i64.min to i64.max)

export function duplicate() returns Integer
	return 1
end 'duplicate'

// --- file: beta/dup.maxon
export typealias Integer = int(i64.min to i64.max)

export function duplicate() returns Integer
	return 2
end 'duplicate'

// --- file: app/main.maxon
function main() returns ExitCode
	return duplicate()
end 'main'
```
```maxoncstderr
error E3004: app/<fragment>:18:9: call to undefined function 'duplicate': a declaration of another module is named with its module, as 'alpha.duplicate' or 'beta.duplicate'
```

<!-- test: bare-sibling-instance-method-call-injects-self -->
A bare call to a SIBLING instance method from inside another method of the same
type binds to that method with the enclosing `self` injected as the implicit
receiver — `bump(amount)` inside `bumpTwice` means `self.bump(amount)`. The call
lowers to a plain `call` op carrying only the user argument; the receiver is
supplied at lowering, not written at the call site. Argument validation must
align the lone user arg past the implicit `__self` slot (param 1), not against
`__self` itself, or it spuriously rejects `amount` as the wrong type for the
receiver. Mirrors the compiler's own `IrModule.addBlock` calling its sibling
`IrModule.createAndRegisterBlock` bare.
```maxon
typealias Count = int(0 to 100)

type Counter
	var total as Count

	static function make() returns Counter
		return Counter{total: 0}
	end 'make'

	function bump(mutates self, amount Count) returns Count
		self.total = try self.total + amount otherwise panic("out of range")
		return self.total
	end 'bump'

	function bumpTwice(mutates self, amount Count) returns Count
		let first = bump(amount)
		return bump(first)
	end 'bumpTwice'
end 'Counter'

function main() returns ExitCode
	var c = Counter.make()
	return c.bumpTwice(5)
end 'main'
```
```exitcode
10
```


<!-- test: bare-call-resolves-free-fn-over-different-arity-method -->
A bare call binds a FREE function — a method (`TypeName.method`) needs an
explicit receiver. When a same-named method has a DIFFERENT non-receiver
signature, the bare call resolves to the free function by argument matching
rather than colliding with the method. Here free `store(arr, index:, value:)`
(3 params, `lib/free.maxon`) coexists with the method `Cache.store(key)` (1
param, `lib/cache.maxon`); a bare `store(xs, index: 0, value: 9)` from a third
file resolves to the free function. Mirrors the compiler's own `set(arr, index:,
value:, sentinel:)` free function coexisting with the `Array.set` method.
```maxon
// --- file: lib/free.maxon
export typealias Code = int(0 to 125)

export function store(base Code, offset Code, scale Code) returns Code
	return try base + offset + scale otherwise panic("out of range")
end 'store'

// --- file: lib/cache.maxon
export type Cache
	export var last as Code

	export static function make() returns Cache
		return Cache{last: 0}
	end 'make'

	export function store(mutates self, key Code)
		self.last = key
	end 'store'
end 'Cache'

// --- file: app/main.maxon
function main() returns ExitCode
	let viaFree = lib.store(2, offset: 3, scale: 4)
	var c = lib.Cache.make()
	c.store(99)
	return viaFree
end 'main'
```
```exitcode
9
```


⭐⭐ **A ROOT DECLARATION OWNS THE BARE KEY, AND THE FOUR CASES BELOW ARE WHAT THAT MEANS.** A contested
free function's registration name is qualified with its module directory — but the root
has no qualifier, so a root declaration's registration name IS the bare name and a bare call
reaches it. The whole-program declaration sweep files every declaration under its bare name first
and re-files a contested one afterwards, so while a contest lasts the bare key is written by every
contestant in fold order and the LAST one wins.

⛔ **SELECTION AND TYPING MUST READ THE SAME DECLARATION.** The merge registry routes the call to the
ROOT's declaration, while the sweep tables' bare key holds whatever the last contestant wrote there.
Typing the call from that stale entry would refuse a value-returning root function with
`E2004: Function 'pick' does not return a value`, bind the `e` of a `try … otherwise (e)` to the
SUBDIRECTORY's error enum and refuse the root's own case as `E3034: unknown enum case`, and let a root
declaration with NO parameter default borrow the subdirectory's, so `pick()` would run the root's body
on the subdirectory's argument. A wrong ANSWER, not a diagnostic.

The premise *"which of the stale bare entries survives does not matter: the only call that reads one
is a bare call to a contested name, and that call is E3095"* holds only when every contestant is in a
SUBDIRECTORY. A root declaration is never one of E3095's candidates — a bare call reaches it — so the
candidate set can never reach the two E3095 requires, and no ambiguity is reported.

<!-- test: root-declaration-owns-the-bare-key -->
A root `pick` that RETURNS a value, contested by a subdirectory's VOID `pick` declared after it.
The bare call is the root's, so it has a value to bind.
```maxon
// --- file: main.maxon
typealias Ms = int(0 to 1000)

function pick(milliseconds Ms) returns Ms
	return try milliseconds + 7 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let r = pick(1)
	print("r={r}\n")
	return 0
end 'main'

// --- file: sub/helper.maxon
public typealias Slot = int(0 to 100)

public function pick(slot Slot)
	print("sub {slot}\n")
end 'pick'
```
```exitcode
0
```
```stdout
r=8
```


<!-- test: root-declaration-owns-the-bare-key-whatever-the-fold-order -->
The same program with the SUBDIRECTORY declared first. This is the ordering control: a bare key
typed by its last writer would pass this order and fail the case above, so the pair separates that
fault from the contest itself.
```maxon
// --- file: sub/helper.maxon
public typealias Slot = int(0 to 100)

public function pick(slot Slot)
	print("sub {slot}\n")
end 'pick'

// --- file: main.maxon
typealias Ms = int(0 to 1000)

function pick(milliseconds Ms) returns Ms
	return try milliseconds + 7 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let r = pick(1)
	print("r={r}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
r=8
```


<!-- test: root-declaration-owns-the-bare-key-throws-clause -->
`returnTypes` is not the only table keyed by the bare name. The `throws` clause is what types the
`(e)` binding of a `try … otherwise`, so a root declaration's clause read from a subdirectory's entry
would bind `e` to the wrong enum and refuse the root's own case. The `e` here is the root's enum.
```maxon
// --- file: main.maxon
enum RootError
	rootBad
end 'RootError'

typealias Ms = int(0 to 1000)

function pick(milliseconds Ms) returns Ms throws RootError
	if milliseconds > 500 'tooBig'
		throw RootError.rootBad
	end 'tooBig'
	return milliseconds + 7
end 'pick'

function main() returns ExitCode
	let r = try pick(1) otherwise (e) 'failed'
		match e 'which'
			rootBad then break
		end 'which'
		return 9
	end 'failed'
	print("r={r}\n")
	return 0
end 'main'

// --- file: sub/helper.maxon
public enum SubError
	subBad
end 'SubError'

public typealias Slot = int(0 to 100)

public function pick(slot Slot) returns Slot throws SubError
	if slot > 50 'tooBig'
		throw SubError.subBad
	end 'tooBig'
	return slot
end 'pick'
```
```exitcode
0
```
```stdout
r=8
```


<!-- test: error.root-declaration-owns-the-bare-key-parameter-defaults -->
Parameter defaults are recorded ONLY by a declaration that has one, so a root declaration with no
default must not borrow the SUBDIRECTORY's: `pick()` would then run the ROOT's body on the
subdirectory's default and print a number the program does not contain. The root declares one required
parameter and omitting it is E3036.
```maxon
// --- file: main.maxon
typealias Ms = int(0 to 1000)

function pick(milliseconds Ms) returns Ms
	return try milliseconds + 7 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let r = pick()
	print("r={r}\n")
	return 0
end 'main'

// --- file: sub/helper.maxon
export typealias Slot = int(0 to 100)

export function pick(slot Slot = 90) returns Slot
	return slot
end 'pick'
```
```maxoncstderr
error E3036: specs/namespaces/error.root-declaration-owns-the-bare-key-parameter-defaults.maxon:10:10: 'pick' expects 1 argument(s) but 0 were provided
```


<!-- test: root-declaration-owns-the-bare-key-default-helper -->
Both declarations default their first parameter, so the scan names both synthesized default helpers
alike. The root's call is filled with the root's `String` default and the subdirectory's with its own.
```maxon
// --- file: main.maxon
typealias Level = int(0 to 125)

function pick(word String = "abc") returns Level
	return try word.count() as Level otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick()} {sub.pick()}\n")
	return 0
end 'main'

// --- file: sub/helper.maxon
export typealias SubLevel = int(0 to 125)

export function pick(n SubLevel = 5) returns SubLevel
	return n
end 'pick'
```
```exitcode
0
```
```stdout
3 5
```


<!-- test: root-declaration-owns-the-bare-key-default-helper-whatever-the-fold-order -->
The same program with the SUBDIRECTORY declared first.
```maxon
// --- file: sub/helper.maxon
export typealias SubLevel = int(0 to 125)

export function pick(n SubLevel = 5) returns SubLevel
	return n
end 'pick'

// --- file: main.maxon
typealias Level = int(0 to 125)

function pick(word String = "abc") returns Level
	return try word.count() as Level otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick()} {sub.pick()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 5
```


<!-- test: contested-subdirectory-default-helpers-keep-their-own-types -->
Two subdirectories default the same position at different types. The first directory's helper is moved
onto its qualified name when the second directory makes the name contested.
```maxon
// --- file: alpha/a.maxon
export typealias AlphaLevel = int(0 to 125)

export function pick(word String = "abc") returns AlphaLevel
	return try word.count() as AlphaLevel otherwise panic("out of range")
end 'pick'

// --- file: beta/b.maxon
export typealias BetaLevel = int(0 to 125)

export function pick(n BetaLevel = 5) returns BetaLevel
	return n
end 'pick'

// --- file: main.maxon
function main() returns ExitCode
	print("{alpha.pick()} {beta.pick()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 5
```

