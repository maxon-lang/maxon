---
feature: signature-type-visibility
status: stable
keywords: [visibility, export, module, public, signature, api, E3167]
category: diagnostics
---

# Signature Type Visibility

## Documentation

A function's signature is part of its visibility contract: whoever may call the function must be able
to name what the call takes. So every type a signature takes must carry a written visibility at least the
function's own. What a function gives back is not asked: a result may be less visible than its function, and a
caller outside the type's reach holds the value without naming its type.

The three tiers, narrowest first — `public` outranks `export` for this rule, so a `public` function may not
name an `export` type:

| modifier | tier word in the diagnostic |
|----------|-----------------------------|
| *(none)* | `unexported` |
| `export`  | `exported` |
| `public` | `public` |

Every type NAMED in a declaration's signature is asked: each parameter type and the
throws type, but not the result type, walked structurally through generic type arguments, tuple elements and function-type
shapes. A type parameter, a primitive, and the inline range inside a ranged alias name no declaration
and are asked nothing; a tuple names no declaration either, though each of its elements does.

A member's OWN modifier decides, not its enclosing type's — an `export type` may hold a `public`
method, and that method is held to the `public` bar. An interface member takes the INTERFACE's written
modifier, because a conformer's caller reaches the requirement through the interface.

```text
typealias ElementIndex = int(0 to 1000)

export function f(i ElementIndex) returns ElementIndex   // E3167, once, at the parameter
	return i
end 'f'
```

One diagnostic per offending (function, type, position), in signature order — parameters left to right,
then the throws clause — anchored at the function NAME:

```text
error E3167: api/lib.maxon:3:17: exported function 'api.f' names unexported typealias 'ElementIndex' in the type of parameter 'i'
```

An `export` or `public` binding is held to the same rule: a top-level `let` and a `static let` member. Its type is the one its initializer gives it, whether or not the
binding writes it, and the alias the initializer was spelled through — a cast's `as Small`, or the
`Tallies` in `Tallies.create()` — is judged with it. The refusal sits at the binding name; a `let` is a
"constant", a `var` a "variable", and the position is "in its type":

```text
enum Status
	big
	small
end 'Status'

export let BIG = Status.big   // E3167
```

```text
error E3167: api/lib.maxon:6:12: exported constant 'api.BIG' names unexported enum 'Status' in its type
```

Widen the type to the binding's tier (`export enum Status`), or narrow the binding (`let BIG`).

Every other surface a declaration exposes is held to the same rule, with its own noun and position:

| surface | noun | position | its tier |
|---------|------|----------|----------|
| an instance field | `field` | `in its type` | the narrower of the field's own modifier and its type's |
| a union case's payload | `union case` | `in the type of payload 'name'` | the union's |
| a typealias | `typealias` | `in its target` | the alias's |
| an `implements` clause, with its `with` arguments | `type`, `enum` or `union` | `in its implements clause` | the declaration's |
| a type's `where` clause | `type` | `in its where clause` | the type's |
| a generic function's or an extension's `where` clause | `function` | `in its where clause` | the function's |
| an `extends` clause | `interface` | `in its extends clause` | the interface's |
| a struct-backed enum's backing record | `enum` | `in its backing record` | the enum's |

An unmarked field is visible only inside its type's directory and is asked nothing. A field or payload is reported at the type it
writes, every other surface at the declaration's name:

```text
enum Mode
	fast
	slow
end 'Mode'

export type Holder
	export var mode as Mode   // E3167
end 'Holder'
```

```text
error E3167: api/lib.maxon:7:21: exported field 'api.Holder.mode' names unexported enum 'Mode' in its type
```

A service's `handle` is its service's tier, so a surface naming `Worker.handle` names `Worker`.

A surface reached from another directory counts as a use of every type it names this way, and so does a surface
of a type that is itself so used: a field of a type only an exported function returns credits the field's
type. That keeps an `export` type that only an exported surface exposes clear of
[E3092](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3092).

### The library is held to it too

A typealias written in `stdlib/` with no modifier is visible only in its library directory's subtree, the
same as anyone's, and any library declaration without `public` is hidden from author code, so user code
that names one — bare or as `stdlib.Name` — is refused where it writes the name. Every alias a `public`
library signature names is therefore written `public` itself.

## Tests

The rule bites where the function outranks a type in its signature.

<!-- test: error.an-export-function-names-a-file-private-parameter-type -->
⭐ **THE PARAMETER IS ASKED AND THE RESULT IS NOT.** The parameter's type is named by whoever calls the function, so it
must be at least as visible as the function, and the diagnostic sits at the function name. The return type is the
same unmarked alias, and it is accepted: a caller outside the alias's module holds the value without naming the type.
```maxon
// --- file: api/lib.maxon
typealias ElementIndex = int(0 to 100)

export function f(i ElementIndex) returns ElementIndex
	return i
end 'f'

// --- file: app/main.maxon
function main() returns ExitCode
	let n = api.f(7)
	print("{n}")
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:17: exported function 'api.f' names unexported typealias 'ElementIndex' in the type of parameter 'i'
```

<!-- test: error.an-export-function-throws-a-file-private-error -->
The throws clause is a signature position: a caller that wants to MATCH on the error has to be able to
name it. The `otherwise` here does not, so nothing but this rule refuses the program.
```maxon
// --- file: api/lib.maxon
enum LibError implements Error
	tooBig
end 'LibError'

export function f(flag bool) returns ExitCode throws LibError
	if flag 'guard'
		throw LibError.tooBig
	end 'guard'
	return 7
end 'f'

// --- file: app/main.maxon
function main() returns ExitCode
	let n = try api.f(false) otherwise 0
	print("{n}")
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:17: exported function 'api.f' names unexported enum 'LibError' in its throws clause
```

<!-- test: an-export-function-returning-an-unmarked-type-is-accepted -->
An `export` function may return a type with no modifier: the result is held without its type being named. `Config` is
unmarked, so only `api/` may name it, and `app/main.maxon` holds the value `api.make()` returns and calls the
`export` method it carries. The program runs.
```maxon
// --- file: api/config.maxon
type Config
	var size as ExitCode

	static function create(size ExitCode) returns Self
		return Self{size: size}
	end 'create'

	export function value() returns ExitCode
		return self.size
	end 'value'
end 'Config'

export function make() returns Config
	return Config.create(7)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let m = api.make()
	return m.value()
end 'main'
```
```exitcode
7
```

<!-- test: a-public-function-returning-an-export-type-is-accepted -->
⭐ **THE TOP OF THE LADDER.** `public` states API surface, and a `public` function may return a type that is merely
`export`: the caller outside the type's tree holds the value without naming the type. Nothing else about this program
differs from a legal one, and it runs.
```maxon
// --- file: api/config.maxon
export type Config
	export var size as ExitCode

	export static function create(size ExitCode) returns Self
		return Self{size: size}
	end 'create'
end 'Config'

public function make() returns Config
	return Config.create(7)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let c = api.Config.create(1)
	let m = api.make()
	return try c.size + m.size otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: error.a-type-argument-counts -->
⭐⭐ **THE WALK IS STRUCTURAL, NOT SURFACE.** `SecretArray` is `export` and passes on its own; the
element it carries does not, and a caller holding the array holds `Secret` values. Asking only the
written name would let every unmarked type out through one exported alias. The alias is asked at its target, and
`all`, which returns the alias, is not asked about its result.
```maxon
// --- file: api/lib.maxon
type Secret
	static function create() returns Self
		return Self{}
	end 'create'
end 'Secret'

export typealias SecretArray = Array with Secret

export function all() returns SecretArray
	var xs = SecretArray.create(0)
	xs.push(Secret.create())
	return xs
end 'all'

// --- file: app/main.maxon
function sizeOf(xs api.SecretArray) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'sizeOf'

function main() returns ExitCode
	return sizeOf(api.all())
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:9:18: exported typealias 'api.SecretArray' names unexported type 'Secret' in its target
```

<!-- test: a-tuple-result-with-an-unmarked-element-is-accepted -->
The tuple itself names no declaration and is asked nothing, and neither is its element `Secret`: a result may be less
visible than its function, so `pair` is accepted and `app/main.maxon` reads the element that it can name.
```maxon
// --- file: api/lib.maxon
type Secret
	static function create() returns Self
		return Self{}
	end 'create'
end 'Secret'

export function pair() returns (Secret, ExitCode)
	return (Secret.create(), 7)
end 'pair'

// --- file: app/main.maxon
function main() returns ExitCode
	let t = api.pair()
	return t.1
end 'main'
```
```exitcode
7
```

<!-- test: error.a-generic-instances-base-type-counts -->
A generic instance names two things and both are asked: the argument, and the BASE the argument is
substituted into. `IntBox` is `export` and its argument `ExitCode` is a primitive, so the argument answers — the
base `Box` does not, and a caller holding the alias holds a `Box`. The alias is asked at its target, and `wrap`,
which returns it, is not asked about its result.
```maxon
// --- file: api/lib.maxon
type Box uses T
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

export typealias IntBox = Box with ExitCode

export function wrap(n ExitCode) returns IntBox
	return IntBox.create(n)
end 'wrap'

// --- file: app/main.maxon
function main() returns ExitCode
	let boxed = api.wrap(7)
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:11:18: exported typealias 'api.IntBox' names unexported type 'Box' in its target
```

<!-- test: error.a-method-outranks-its-parameter-type -->
⭐ **THE MEMBER'S OWN MODIFIER IS THE BAR, NOT ITS TYPE'S.** `Box` is `export`, so `Slot` would pass
against the type — the member says `public`, and it is the member that is held. The anchor is the
member NAME, one tab in: a tab is one column, so `get` sits at column 18.
```maxon
// --- file: api/lib.maxon
typealias Slot = int(0 to 100)

export type Box
	export static function create() returns Self
		return Self{}
	end 'create'

	public function get(index Slot) returns bool
		return index > 3
	end 'get'
end 'Box'

// --- file: app/main.maxon
function main() returns ExitCode
	let b = api.Box.create()
	return 7 if b.get(7) else 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:10:18: public function 'api.Box.get' names unexported typealias 'Slot' in the type of parameter 'index'
```

<!-- test: error.a-user-name-containing-union-cases-is-still-checked -->
`unionCasesFor` is a method its author wrote, whose qualified name only CONTAINS the word a union's
companion member is named by: it is held to its `export` like any other method.
```maxon
// --- file: api/lib.maxon
typealias Slot = int(0 to 100)

export type Holder
	export static function create() returns Self
		return Self{}
	end 'create'

	export function unionCasesFor(index Slot) returns bool
		return index > 3
	end 'unionCasesFor'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	let h = api.Holder.create()
	return 7 if h.unionCasesFor(7) else 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:10:18: exported function 'api.Holder.unionCasesFor' names unexported typealias 'Slot' in the type of parameter 'index'
```

<!-- test: a-public-interface-requirement-may-return-an-unmarked-type -->
An interface requirement writes no modifier of its own, so it takes the INTERFACE's tier. Its parameters are asked at
that tier, and its result is not: a caller reaches `size` through `Sized` and holds what it returns without naming
the alias. `Count` is unmarked, and the program runs.
```maxon
// --- file: api/lib.maxon
typealias Count = int(0 to 100)

public interface Sized
	function size() returns Count
end 'Sized'

type Box implements Sized
	function size() returns Count
		return 7
	end 'size'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

export function boxSize() returns ExitCode
	let b = Box.create()
	return b.size() as ExitCode
end 'boxSize'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.boxSize()
end 'main'
```
```exitcode
7
```

<!-- test: an-export-interface-requirement-may-return-an-unmarked-type -->
An `export` interface's requirement takes the interface's tier too, and its result is not asked: `app` holds a `Sized`
from `make` and reads what `size` returns without naming `Count`, which is unmarked.
```maxon
// --- file: api/lib.maxon
typealias Count = int(0 to 100)

export interface Sized
	function size() returns Count
end 'Sized'

type Box implements Sized
	function size() returns Count
		return 7
	end 'size'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

export function make() returns Sized
	return Box.create()
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let s = api.make()
	return s.size() as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-public-interface-requirement-may-return-an-unmarked-generic-alias -->
A generic alias is a declaration like a ranged one, and a requirement's result is not asked about it. `Tallies` is
unmarked and `Stocked` is `public`: whatever can name `Stocked` holds what `items` returns without naming the alias.
The program runs.
```maxon
// --- file: api/lib.maxon
typealias Tallies = Array with ExitCode

public interface Stocked
	function items() returns Tallies
end 'Stocked'

type Shelf implements Stocked
	function items() returns Tallies
		var xs = Tallies.create(0)
		xs.push(7)
		return xs
	end 'items'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Shelf'

export function stock() returns ExitCode
	let s = Shelf.create()
	return try s.items().count() as ExitCode otherwise panic("out of range")
end 'stock'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.stock()
end 'main'
```
```exitcode
1
```

<!-- test: error.a-narrower-alias-as-an-instance-argument-in-an-interface-requirement-is-refused -->
The structural walk reaches a requirement's parameters too. `Secrets` is `export`, but the element it carries
is the unmarked `Secret`, and a conformer's caller hands `keep` an array of them.
```maxon
// --- file: api/lib.maxon
typealias Secret = int(0 to 9)

export typealias Secrets = Array with Secret

export interface Keeper
	function keep(xs Secrets) returns ExitCode
end 'Keeper'

type Vault implements Keeper
	function keep(xs Secrets) returns ExitCode
		return try xs.count() as ExitCode otherwise panic("out of range")
	end 'keep'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Vault'

export function hold() returns ExitCode
	var xs = Secrets.create(0)
	xs.push(4)
	return Vault.create().keep(xs)
end 'hold'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.hold()
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.a-narrower-alias-as-an-instance-argument-in-an-interface-requirement-is-refused.maxon:5:18: exported typealias 'api.Secrets' names unexported typealias 'Secret' in its target
error E3167: api/specs/signature-type-visibility/error.a-narrower-alias-as-an-instance-argument-in-an-interface-requirement-is-refused.maxon:8:11: exported function 'api.Keeper.keep' names unexported typealias 'Secret' in the type of parameter 'xs'
```

<!-- test: error.an-interface-inner-alias-over-a-file-private-type-is-refused -->
An alias declared inside an interface body is as visible as its right-hand side, not as its interface.
`ElementArray` sits inside the `export` interface `Keeper`, but it carries the unmarked `Foo`, and a
conformer's caller hands `keep` an array of them.
```maxon
// --- file: api/lib.maxon
typealias Foo = int(0 to 9)

export interface Keeper
	typealias ElementArray = Array with Foo
	function keep(xs ElementArray) returns ExitCode
end 'Keeper'

type Vault implements Keeper
	typealias ElementArray = Array with Foo

	static function create() returns Self
		return Self{}
	end 'create'

	static function sample() returns ElementArray
		var xs = ElementArray.create(0)
		xs.push(4)
		return xs
	end 'sample'

	function keep(xs ElementArray) returns ExitCode
		return try xs.count() as ExitCode otherwise panic("out of range")
	end 'keep'
end 'Vault'

export function hold() returns ExitCode
	return Vault.create().keep(Vault.sample())
end 'hold'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.hold()
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:11: exported function 'api.Keeper.keep' names unexported typealias 'Foo' in the type of parameter 'xs'
```

<!-- test: error.a-stdlib-internal-alias-is-not-nameable-from-user-code -->
⭐⭐ **THE LIBRARY IS HELD TO THE SAME RULE, AND THIS IS WHAT THAT COSTS USER CODE.**
`stdlib/Math.maxon:8` writes `typealias SeriesTermLimit = int(2 to 64)` with no modifier; its one
reader is `Math.lnBySeries`, an unmarked static, and no other library file names it. It is an
implementation detail of one function's term count, and nothing about `Math`'s public surface says it
exists. It is unmarked, so for the author it does not exist: the compiler gives the answer it gives for a
name that nothing declares, and says nothing of a file the author cannot edit.
```maxon
// --- file: api/lib.maxon
export function seriesLimit() returns ExitCode
	let n = 8 as SeriesTermLimit
	print("{n}")
	return 0
end 'seriesLimit'

// --- file: app/main.maxon
function main() returns ExitCode
	return seriesLimit()
end 'main'
```
```maxoncstderr
error E3011: api/specs/signature-type-visibility/error.a-stdlib-internal-alias-is-not-nameable-from-user-code.maxon:4:12: Unknown type 'SeriesTermLimit'
error E3004: app/specs/signature-type-visibility/error.a-stdlib-internal-alias-is-not-nameable-from-user-code.maxon:11:9: call to undefined function 'seriesLimit': a declaration of another module is named with its module, as 'api.seriesLimit'
```

<!-- test: error.an-export-function-names-an-unmarked-type-declared-in-another-file -->
The declaring file is not the naming file. `Config` is unmarked, so `api/lib.maxon` may name it and
`app/main.maxon` may not — which is exactly the gap the rule closes, and the only shape in this file
where the type and the function are written in two different files. The parameter of `sizeOf` is asked, and the
result of `make` is not.
```maxon
// --- file: api/other.maxon
type Config
	var size as ExitCode

	static function create(size ExitCode) returns Self
		return Self{size: size}
	end 'create'
end 'Config'

// --- file: api/lib.maxon
export function make() returns Config
	return Config.create(7)
end 'make'

export function sizeOf(c Config) returns ExitCode
	return c.size
end 'sizeOf'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.sizeOf(api.make())
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:16:17: exported function 'api.sizeOf' names unexported type 'Config' in the type of parameter 'c'
```

Now the guards. Each is legal: the rule is a floor under the function's own
tier, and nothing below that floor is an error.

<!-- test: a-file-private-function-may-name-a-public-type -->
The bar is one-directional. A narrow function may name anything it can see — `scoreOf` is
unmarked and names two `public` declarations, which is the common case and must stay silent.
```maxon
// --- file: api/lib.maxon
public typealias Score = int(0 to 100)

public type Holder
	public var score as Score

	public static function create(score Score) returns Self
		return Self{score: score}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
function scoreOf(h api.Holder) returns api.Score
	return h.score
end 'scoreOf'

function main() returns ExitCode
	return scoreOf(api.Holder.create(11)) as ExitCode
end 'main'
```
```exitcode
11
```

<!-- test: a-type-parameter-names-no-declaration -->
⭐ **`T` IS NOT A DECLARATION AND HAS NO TIER.** `create` and `get` are `export` and their signatures
name `T`, which every instantiation supplies — asking `T` for a modifier would refuse every generic
type's exported surface.
```maxon
// --- file: api/lib.maxon
export typealias Tally = int(0 to 100)

export type Box uses T
	export var item as T

	export static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function get() returns T where T implements Copyable
		return self.item.clone()
	end 'get'
end 'Box'

// --- file: app/main.maxon
typealias TallyBox = api.Box with api.Tally

function main() returns ExitCode
	let b = TallyBox.create(11)
	return b.get() as ExitCode
end 'main'
```
```exitcode
11
```

<!-- test: a-type-parameter-named-like-a-file-private-type-is-not-judged -->
Inside `Bag`, `Item` is `Bag`'s type parameter, whatever else in the file holds the name. The unmarked
`type Item` beside it is a different declaration, and `first` names only the parameter, so nothing is asked.
```maxon
// --- file: api/lib.maxon
type Item
	export let n as ExitCode

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

export type Bag uses Item
	export var held as Item

	export static function create(held Item) returns Self where Item implements Copyable
		return Self{held: held.clone()}
	end 'create'

	export function first() returns Item where Item implements Copyable
		return self.held.clone()
	end 'first'
end 'Bag'

export function seed() returns ExitCode
	return Item.create(4).n
end 'seed'

// --- file: app/main.maxon
typealias Tally = int(0 to 100)

typealias TallyBag = api.Bag with Tally

function main() returns ExitCode
	let b = TallyBag.create(7)
	return try (b.first() as ExitCode) + api.seed() otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: a-public-function-naming-a-family-alias-beside-an-export-interface-is-judged-by-the-alias -->
`lib/` exports an interface `X` and `digits.maxon` declares a `public typealias X` of its own: two
declarations of one name. `f` names the alias, which is `public` like `f`, so the interface's narrower tier
is never asked. The root's own declaration is spelled `export.X`, because `digits.maxon` sees `lib/`'s too.
```maxon
// --- file: lib/shape.maxon
export interface X
	function size() returns ExitCode
end 'X'

// --- file: digits.maxon
public typealias X = int(0 to 9)

public function f(v export.X) returns ExitCode
	return v as ExitCode
end 'f'

// --- file: app/main.maxon
type Meter implements lib.X
	static function create() returns Self
		return Self{}
	end 'create'

	export function size() returns ExitCode
		return 0
	end 'size'
end 'Meter'

function sizeOf(s lib.X) returns ExitCode
	return s.size()
end 'sizeOf'

function main() returns ExitCode
	return try export.f(7) + sizeOf(Meter.create()) otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-function-naming-an-alias-beside-an-invisible-interface-of-its-name-is-judged-by-the-alias -->
`lib/`'s interface `X` is unmarked, so the root cannot see it and its bare `X` means its own `public` alias.
`f` names that alias, at `f`'s own tier; the interface is never asked.
```maxon
// --- file: lib/shape.maxon
interface X
	function size() returns ExitCode
end 'X'

// --- file: lib/use.maxon
type Meter implements lib.X
	static function create() returns Self
		return Self{}
	end 'create'

	function size() returns ExitCode
		return 2
	end 'size'
end 'Meter'

function sizeOf(s lib.X) returns ExitCode
	return s.size()
end 'sizeOf'

export function libCode() returns ExitCode
	return sizeOf(Meter.create())
end 'libCode'

// --- file: digits.maxon
public typealias X = int(0 to 9)

public function f(v X) returns ExitCode
	return v as ExitCode
end 'f'

// --- file: app/main.maxon
function main() returns ExitCode
	let n = export.f(7) + lib.libCode()
	print("{n}\n")
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```
```stdout
9
```

<!-- test: an-inner-alias-in-an-exported-method-is-not-judged-as-the-files-same-named-alias -->
Inside `Wrapper`, a bare `Idx` means `Wrapper`'s own alias, whatever the file declares under the same name.
`at` names that inner alias, which is `export` like `at` and whose right-hand side is a range naming no
declaration, so `at` is legal and the unmarked `Idx` beside it is never asked. `7` is outside the file's
`Idx` and inside the inner one.
```maxon
// --- file: api/lib.maxon
typealias Idx = int(0 to 3)

export type Wrapper
	export typealias Idx = int(0 to 9)

	export static function make() returns Self
		return Self{}
	end 'make'

	export function at(i Idx) returns ExitCode
		return i as ExitCode
	end 'at'
end 'Wrapper'

function seed() returns Idx
	return 2
end 'seed'

export function base() returns ExitCode
	let n = seed()
	return n as ExitCode
end 'base'

// --- file: app/main.maxon
function main() returns ExitCode
	let n = api.Wrapper.make().at(7) + api.base()
	print("{n}\n")
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```
```stdout
9
```

<!-- test: error.an-unmarked-inner-alias-in-an-exported-signature-is-refused -->
A type's inner alias carries its own modifier like any other member, and an unmarked one is unmarked
however visible its type is. `Idx` sits inside the `export` type `Wrapper` with no modifier, so the
`export` method `at` names an unmarked alias.
```maxon
// --- file: api/lib.maxon
export type Wrapper
	typealias Idx = int(0 to 9)

	export static function make() returns Self
		return Self{}
	end 'make'

	export function at(i Idx) returns ExitCode
		return i as ExitCode
	end 'at'
end 'Wrapper'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Wrapper.make().at(7)
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.an-unmarked-inner-alias-in-an-exported-signature-is-refused.maxon:10:18: exported function 'api.Wrapper.at' names unexported typealias 'Wrapper.Idx' in the type of parameter 'i'
```

<!-- test: error.an-extension-in-another-file-naming-a-file-private-inner-alias-is-refused -->
An extension written in another directory names the type's unmarked inner alias `Arr`, which is visible only
in `api/`, so `more/more.maxon` cannot name it at all, and the `export` method `f` could not
hand it to a caller either.
```maxon
// --- file: api/lib.maxon
export type Wrapper
	typealias Arr = Array with ExitCode

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Wrapper'

// --- file: more/more.maxon
export extension Wrapper
	export function f(xs Arr) returns ExitCode
		return xs.count() as ExitCode
	end 'f'
end 'Wrapper'

// --- file: app/main.maxon
function main() returns ExitCode
	return Wrapper.make().f([4])
end 'main'
```
```maxoncstderr
error E2004: app/specs/signature-type-visibility/error.an-extension-in-another-file-naming-a-file-private-inner-alias-is-refused.maxon:20:9: Undefined variable 'Wrapper': a declaration of another module is named with its module, as 'api.Wrapper'
error E3011: more/specs/signature-type-visibility/error.an-extension-in-another-file-naming-a-file-private-inner-alias-is-refused.maxon:12:18: Unknown type 'Wrapper': a declaration of another module is named with its module, as 'api.Wrapper'
error E3008: more/specs/signature-type-visibility/error.an-extension-in-another-file-naming-a-file-private-inner-alias-is-refused.maxon:13:23: 'Arr' is not exported from module api: mark it 'export' to use it from module more
```

<!-- test: error.a-qualified-file-private-inner-alias-from-another-file-is-refused -->
Qualifying the name does not widen it. `Wrapper.Idx` is unmarked, so it is unmarked to `api/lib.maxon`
however visible `Wrapper` is, and `app/main.maxon` cannot name it as `Wrapper.Idx` any more than bare.
```maxon
// --- file: api/lib.maxon
export type Wrapper
	typealias Idx = int(0 to 9)

	export static function make() returns Self
		return Self{}
	end 'make'

	export function code() returns ExitCode
		return 2
	end 'code'
end 'Wrapper'

// --- file: app/main.maxon
function g(i api.Wrapper.Idx) returns ExitCode
	return i as ExitCode
end 'g'

function main() returns ExitCode
	return g(3) + api.Wrapper.make().code()
end 'main'
```
```maxoncstderr
error E3008: app/specs/signature-type-visibility/error.a-qualified-file-private-inner-alias-from-another-file-is-refused.maxon:16:14: 'Wrapper.Idx' is not exported from module api: mark it 'export' to use it from module app
```

<!-- test: error.a-per-instance-spelling-of-a-file-private-inner-alias-is-refused -->
An instance alias reaches the same member. `Pools` names `Pool with ExitCode`, so `Pools.Idx` is that
instance's copy of `Pool`'s unmarked inner alias, unmarked to `api/lib.maxon`, and naming it from
`app/main.maxon` is refused as the generic's own spelling is.
```maxon
// --- file: api/lib.maxon
export type Pool uses T
	typealias Idx = int(0 to 9)
	var item as T

	export static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function code() returns ExitCode
		return 2
	end 'code'
end 'Pool'

// --- file: app/main.maxon
typealias Pools = api.Pool with ExitCode

function g(i Pools.Idx) returns ExitCode
	return i as ExitCode
end 'g'

function main() returns ExitCode
	return g(3) + Pools.create(1).code()
end 'main'
```
```maxoncstderr
error E3008: app/specs/signature-type-visibility/error.a-per-instance-spelling-of-a-file-private-inner-alias-is-refused.maxon:19:14: 'Pool.Idx' is not exported from module api: mark it 'export' to use it from module app
```

<!-- test: equal-tiers-are-legal -->
Equal is enough at every tier — the rule asks "at least as visible", not "wider". Both pairs are here
in one program so that a check written as a strict comparison fails on both.
```maxon
// --- file: api/lib.maxon
public typealias Score = int(0 to 100)

typealias Slot = int(0 to 100)

public function scored(s Score) returns Score
	return s
end 'scored'

function slotted(s Slot) returns Slot
	return s
end 'slotted'

// --- file: api/main.maxon
function widen(s Score, t Slot) returns ExitCode
	print("{s}{t}")
	return 0
end 'widen'

function main() returns ExitCode
	return widen(scored(4), t: slotted(3))
end 'main'
```
```exitcode
0
```
```stdout
43
```

<!-- test: a-users-own-byte-does-not-judge-the-librarys-signatures -->
⭐⭐ **THE LIBRARY IS NEVER HELD AGAINST AN AUTHOR'S DECLARATION.** `api/lib.maxon` declares its own
`export typealias Byte`, and `stdlib/` is full of `public` signatures naming a `Byte` of its own. Those
two names never meet: a library file resolves a bare name to the library's declaration, and a signature
written in `stdlib/` is measured against the library's own tiers. Without that, one `export typealias`
in a user file reports E3167 against a dozen library declarations the author never opened.
```maxon
// --- file: api/lib.maxon
export typealias Byte = int(300 to 1000)

export function widen(b Byte) returns Byte
	return b
end 'widen'

// --- file: app/main.maxon
function main() returns ExitCode
	let s = "hi"
	var n = 0 as ExitCode
	for b in s.bytes() 'each'
		n = try n + (b as ExitCode) otherwise panic("out of range")
	end 'each'
	return try (n + ((api.widen(400) - 400) as ExitCode)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
209
```

<!-- test: a-users-own-generic-alias-does-not-reach-the-librarys-readers -->
⭐ **THE SAME LAYER RULE AT THE GENERIC-INSTANCE DOOR.** `api/lib.maxon` declares an `export typealias
ByteArray` of its own, over a two-byte element, and `stdlib/File.maxon` declares the library's. `stdlib/Sha2.maxon`
declares none of the name and its `public function sha256(data ByteArray) returns ByteArray` names it, so
the library's own declaration has to answer there; the author's alias answers only where the author wrote
it.
```maxon
// --- file: api/lib.maxon
export typealias Tally = int(0 to 1000)

export typealias ByteArray = Array with Tally

export function widest(xs ByteArray) returns Tally
	var top = 0 as Tally
	for x in xs 'each'
		top = x if x > top else top
	end 'each'
	return top
end 'widest'

// --- file: app/main.maxon
function main() returns ExitCode
	let digest = sha256("hi".toByteArray())
	var tallies = api.ByteArray.create(0)
	tallies.push(900)
	return try ((api.widest(tallies) - 900) + (digest.count() as api.Tally)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
32
```

<!-- test: error.a-reached-unmarked-demand-does-not-excuse-an-export -->
⚠ **A REACHED DEMAND EXCUSES ONLY THE TIER IT ASKS FOR.** `hold` is unmarked and `pkg/sub/user.maxon`
reaches it, so the demand on `Item` is reached — but what an unmarked function needs is an unmarked type.
`Item` is `export`, nothing outside `pkg/` names it, and E3092 is the verdict the audit gives without the
demand at all.
```maxon
// --- file: pkg/lib.maxon
export type Item
	export var n as ExitCode

	export static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

function hold(it Item) returns ExitCode
	return it.n
end 'hold'

public function run() returns ExitCode
	return hold(Item.create(7))
end 'run'

// --- file: pkg/sub/user.maxon
public function entry() returns ExitCode
	return pkg.run()
end 'entry'

// --- file: main.maxon
function main() returns ExitCode
	return pkg.sub.entry()
end 'main'
```
```maxoncstderr
error E3092: pkg/<fragment>:3:13: exported type 'Item' is never referenced outside its declaring directory
```

<!-- test: error.a-contested-generic-alias-is-judged-by-the-readers-own-declaration -->
⚠ **THE TIER IS THE READER'S DECLARATION'S, NOT THE FIRST ONE FILED UNDER THE NAME.** The library declares a
`public` `StringArray`, and `pkg/lib.maxon` keeps an unmarked one of its own, which is what its bare
`StringArray` means because the library takes no part in ambiguity. `pkg.apply` is `export` and its `Handler`
is spelled over `pkg/lib.maxon`'s `StringArray`, so that is the declaration it is held against — a door that
answered with the library's declaration would read its `public` tier and refuse nothing, as it refuses nothing
for `alpha.count`, whose `StringArray` IS the library's.
```maxon
// --- file: alpha/lib.maxon
export typealias Tally = int(0 to 100)

export function count(b StringArray) returns Tally
	return try b.count() as Tally otherwise panic("out of range")
end 'count'

// --- file: pkg/lib.maxon
typealias StringArray = Array with alpha.Tally

export typealias Handler = function(StringArray) returns alpha.Tally

export function apply(h Handler, b StringArray) returns alpha.Tally
	return h(b)
end 'apply'

// --- file: app/main.maxon
function main() returns ExitCode
	var b = StringArray.create(0)
	b.push("x")
	return alpha.count(b) as ExitCode
end 'main'
```
```maxoncstderr
error E3167: pkg/specs/signature-type-visibility/error.a-contested-generic-alias-is-judged-by-the-readers-own-declaration.maxon:12:18: exported typealias 'pkg.Handler' names unexported typealias 'StringArray' in its parameter 1
error E3167: pkg/specs/signature-type-visibility/error.a-contested-generic-alias-is-judged-by-the-readers-own-declaration.maxon:14:17: exported function 'pkg.apply' names unexported typealias 'StringArray' in the type of parameter 'b'
error E3167: pkg/specs/signature-type-visibility/error.a-contested-generic-alias-is-judged-by-the-readers-own-declaration.maxon:14:17: exported function 'pkg.apply' names unexported typealias 'StringArray' in the type of parameter 'h'
```

<!-- test: error.an-alias-walked-from-another-file-judges-its-components-in-its-own-file -->
⚠ **AN ALIAS'S COMPONENTS MEAN WHAT THEY MEAN WHERE THE ALIAS IS WRITTEN.** `Handler` is declared in
`pkg/lib.maxon`, whose bare `StringArray` is its own unmarked alias. `pkg/use.maxon` declares no
`StringArray`, so there the bare name would mean the library's `public` one. `apply` is written in
`pkg/use.maxon`, but the `StringArray` it reaches through `Handler` is `pkg/lib.maxon`'s, and that is the
declaration it is held against.
```maxon
// --- file: pkg/lib.maxon
typealias StringArray = Array with ExitCode

export typealias Handler = function(StringArray) returns ExitCode

// --- file: pkg/use.maxon
export function apply(h Handler) returns ExitCode
	return h([7])
end 'apply'

// --- file: app/main.maxon
function main() returns ExitCode
	return pkg.apply(function(xs) gives try xs.count() as ExitCode otherwise panic("out of range"))
end 'main'
```
```maxoncstderr
error E3167: pkg/specs/signature-type-visibility/error.an-alias-walked-from-another-file-judges-its-components-in-its-own-file.maxon:5:18: exported typealias 'pkg.Handler' names unexported typealias 'StringArray' in its parameter 1
error E3167: pkg/specs/signature-type-visibility/error.an-alias-walked-from-another-file-judges-its-components-in-its-own-file.maxon:8:17: exported function 'pkg.apply' names unexported typealias 'StringArray' in the type of parameter 'h'
```

<!-- test: error.a-function-alias-over-a-file-private-instance-element-is-refused -->
A function alias's parameter that is a generic alias is asked like any other component. `Cb` is `export`,
and its parameter `Secrets` is unmarked, so `f` names an unmarked alias. The walk stops at the first
narrower declaration it reaches, so `Secret` inside `Secrets` is not reported as well.
```maxon
// --- file: api/lib.maxon
typealias Secret = int(0 to 9)

typealias Secrets = Array with Secret

export typealias Cb = function(Secrets) returns ExitCode

export function f(cb Cb) returns ExitCode
	var xs = Secrets.create(0)
	xs.push(4)
	return cb(xs)
end 'f'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.f(function(xs) gives try xs.count() as ExitCode otherwise panic("out of range"))
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.a-function-alias-over-a-file-private-instance-element-is-refused.maxon:7:18: exported typealias 'api.Cb' names unexported typealias 'Secrets' in its parameter 1
error E3167: api/specs/signature-type-visibility/error.a-function-alias-over-a-file-private-instance-element-is-refused.maxon:9:17: exported function 'api.f' names unexported typealias 'Secrets' in the type of parameter 'cb'
```

<!-- test: error.a-file-private-tuple-alias-in-an-exported-signature-is-refused -->
A tuple alias is a declaration like any other alias form. The tuple it stands for names no declaration, but
the ALIAS does, and the parameter is written with the alias, so the alias's own tier is asked.
```maxon
// --- file: api/lib.maxon
typealias Pair = (ExitCode, ExitCode)

export function first(p Pair) returns ExitCode
	return p.0
end 'first'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.first((7, 1))
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:17: exported function 'api.first' names unexported typealias 'Pair' in the type of parameter 'p'
```

## A service MESSAGE is judged at its service type's tier

An `export`/`public` INSTANCE method of a spawned type is not an ordinary member: `export` there spells
MESSAGE, which is what puts the method on `Worker.handle` (`specs/services.md:701`). What a message's
signature has to be nameable from is therefore whoever can name the SERVICE TYPE, not whoever can name
the word `export` — so a message is held to its service type's written tier. Every other member keeps
the rule above: its own modifier is the bar.

<!-- test: a-service-message-may-name-a-file-private-type -->
⭐⭐ **THE MESSAGE'S `export` MEANS "MESSAGE", NOT "WIDER THAN THE TYPE".** `Worker` is unmarked and so
is `Report`, and the only spelling that can reach `run` is a handle produced by a `spawn` written in this
same directory — nothing outside it can name the type, hold the handle or see the reply. Judging `run` by its
own modifier reports E3167 on a reply no other directory can even receive, which would make every unmarked
service's message surface unwritable over the service's own types.
```maxon
// --- file: api/lib.maxon
typealias Tally = int(0 to 100)

type Report
	export let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Report'

service Worker
	var seed as Tally

	static function create(seed Tally) returns Self
		return Self{seed: seed}
	end 'create'

	export function run() returns Report
		return Report.create(self.seed)
	end 'run'
end 'Worker'

export function tally() returns ExitCode
	let h = spawn Worker.create(7)
	let r = try await h.run() otherwise Report.create(0)
	let result = r.n as ExitCode
	h.handle.shutdown()
	h.wait()
	return result
end 'tally'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.tally()
end 'main'
```
```exitcode
7
```

<!-- test: a-public-services-message-may-return-a-file-private-type -->
⭐⭐ **A MESSAGE'S REPLY IS A RESULT, AND A RESULT IS NOT ASKED.** This program is the case above with `public` written on
`service Worker`; every other byte is the same. Any file may name `Worker`, spawn one and hold the handle `run`
sits on, and `Report` is not nameable there: a result may be less visible than its function, so `run` is accepted and
`api.tally()` runs the whole exchange.
```maxon
// --- file: api/lib.maxon
typealias Tally = int(0 to 100)

type Report
	export let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Report'

public service Worker
	var seed as Tally

	static function create(seed Tally) returns Self
		return Self{seed: seed}
	end 'create'

	export function run() returns Report
		return Report.create(self.seed)
	end 'run'
end 'Worker'

export function tally() returns ExitCode
	let h = spawn Worker.create(7)
	let r = try await h.run() otherwise Report.create(0)
	let result = r.n as ExitCode
	h.handle.shutdown()
	h.wait()
	return result
end 'tally'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.tally()
end 'main'
```
```exitcode
7
```

<!-- test: an-export-message-of-a-public-service-may-take-an-exported-type -->
A message is held to the narrower of its own modifier and its service's, and its service's message union asks no more of it:
`run` is `export`, so it may take the `export` type `Report`, though `Worker` is `public`.
```maxon
// --- file: api/lib.maxon
export typealias Tally = int(0 to 100)

export type Report
	export let n as Tally

	export static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Report'

public service Worker
	var seed as Tally

	export static function create() returns Self
		return Self{seed: 0}
	end 'create'

	export function run(mutates self, consumes report Report) returns Tally
		self.seed = report.n
		return self.seed
	end 'run'
end 'Worker'

// --- file: app/main.maxon
function main() returns ExitCode
	let h = spawn api.Worker.create()
	let n = try await h.run(api.Report.create(7)) otherwise 0
	h.handle.shutdown()
	h.wait()
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: error.a-contested-function-alias-is-named-as-written -->
Two directories declare an unmarked `Op` over two shapes, so each declaration is held under a name of its
own inside the compiler. The refusal still names `Op`, which is what the author wrote.
```maxon
// --- file: aaa/a.maxon
export typealias Small = int(0 to 1000)

typealias Op = function(Small) returns Small

export function twice(f Op) returns Small
	return f(f(1))
end 'twice'

// --- file: zzz/z.maxon
typealias Op = function(ExitCode) returns ExitCode

function applyOp(f Op) returns ExitCode
	return f(1)
end 'applyOp'

export function once() returns ExitCode
	return applyOp(function(x) gives x)
end 'once'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (aaa.twice(function(x) gives try x + 1 otherwise panic("out of range")) as ExitCode) + zzz.once() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3167: aaa/specs/signature-type-visibility/error.a-contested-function-alias-is-named-as-written.maxon:7:17: exported function 'aaa.twice' names unexported typealias 'Op' in the type of parameter 'f'
```

## A top-level binding is judged by its type

<!-- test: error.an-exported-let-of-a-file-private-enum-type-is-refused -->
A binding is part of the surface its tier opens, and a reader of `BIG` holds a `Status` it has no spelling for.
The refusal sits at the binding NAME, in the words a function gets, and the noun is the binding's own — a
`let` is a "constant" and a `var` a "variable".
```maxon
// --- file: api/lib.maxon
enum Status
	big
	small
end 'Status'

export let BIG = Status.big

// --- file: app/main.maxon
function main() returns ExitCode
	return 7 if api.BIG == api.BIG else 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:12: exported constant 'api.BIG' names unexported enum 'Status' in its type
```

<!-- test: error.a-public-let-of-an-unmarked-enum-is-refused -->
`public` outranks every other tier, so a `public` binding may not hold even an `export` type, and an unmarked
enum is two tiers short. The type here comes from the initializer: `Config.small` is the whole of what
says what `DEFAULT` holds.
```maxon
// --- file: api/config.maxon
enum Config
	small
	large
end 'Config'

public let DEFAULT = Config.small

// --- file: api/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:12: public constant 'api.DEFAULT' names unexported enum 'Config' in its type
```

<!-- test: error.an-exported-let-of-an-inferred-file-private-enum-is-refused -->
No type is written anywhere on the binding: the enum is the value of the initializer and nothing else
names it.

⚠ `SHARED` is read nowhere outside `api/lib.maxon`, which is E3092, and `checkUnusedExports` audits only a
program no other check has refused (`UnusedExportCheck`), so the stderr below is the whole of it. A
reader that touched `SHARED` would be refused at its own use, before this pass runs.
```maxon
// --- file: api/lib.maxon
enum Secret
	hidden
	shown
end 'Secret'

export let SHARED = Secret.hidden

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:12: exported constant 'api.SHARED' names unexported enum 'Secret' in its type
```

<!-- test: error.an-export-static-let-of-a-file-private-enum-type-is-refused -->
A `static let` is a binding with a tier of its own, and the member's own modifier is the bar, not its type's:
`Holder` is `export` and `Status` is not.
```maxon
// --- file: api/lib.maxon
enum Status
	big
	small
end 'Status'

export type Holder
	export static let DEFAULT = Status.big
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return 7 if api.Holder.DEFAULT == api.Holder.DEFAULT else 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:9:20: exported constant 'api.Holder.DEFAULT' names unexported enum 'Status' in its type
```

<!-- test: error.an-exported-let-cast-to-a-file-private-alias-is-refused -->
A constant keeps the alias its initializer was cast to, and the alias is a declaration like any other.
```maxon
// --- file: api/lib.maxon
typealias Small = int(0 to 100)

export let CAP = 50 as Small

// --- file: app/main.maxon
function main() returns ExitCode
	return api.CAP as ExitCode
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:12: exported constant 'api.CAP' names unexported typealias 'Small' in its type
```

<!-- test: error.an-exported-let-built-through-a-file-private-generic-alias-is-refused -->
The alias the initializer was spelled through is the binding's own spelling of its type. `Array with ExitCode` is
nameable by anyone, `Tallies` is not, and the binding is read under that name.
```maxon
// --- file: api/lib.maxon
typealias Tallies = Array with ExitCode

export let EMPTY = Tallies.create(0)

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.EMPTY.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:12: exported constant 'api.EMPTY' names unexported typealias 'Tallies' in its type
```

<!-- test: an-exported-let-of-an-exported-enum-is-legal -->
The control for the refusals above: `Status` is `export`, so `BIG` may hold one. The reader names no type —
`main` matches on the cases — and the type is still credited as needed by `BIG`, so the unused-export
audit has nothing to say about it.
```maxon
// --- file: api/lib.maxon
export enum Status
	big
	small
end 'Status'

export let BIG = Status.big

// --- file: app/main.maxon
function main() returns ExitCode
	return match api.BIG 'which'
		big gives 7
		small gives 1
	end 'which'
end 'main'
```
```exitcode
7
```

<!-- test: a-file-private-let-of-a-file-private-type-is-legal -->
A binding no narrower than its type is not asked anything: both are unmarked, and nothing outside
`api/lib.maxon` can reach either.
```maxon
// --- file: api/lib.maxon
enum Status
	big
	small
end 'Status'

let BIG = Status.big

export function code() returns ExitCode
	return match BIG 'which'
		big gives 7
		small gives 1
	end 'which'
end 'code'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.code()
end 'main'
```
```exitcode
7
```

<!-- test: exported-lets-of-scalar-string-and-array-types-are-legal -->
Primitives, `String` and a library container name no declaration an author wrote, so no tier is asked of them.
```maxon
// --- file: api/lib.maxon
export let LIMIT = 7

export let GREETING = "hi"

export let PRIMES = [2, 3, 5]

// --- file: app/main.maxon
function main() returns ExitCode
	print("{api.GREETING}{api.PRIMES.count()}")
	return api.LIMIT
end 'main'
```
```exitcode
7
```
```stdout
hi3
```

<!-- test: an-inferred-library-type-is-not-judged-as-a-same-named-private-one -->
`api/lib.maxon` declares an unmarked `Ordering` of its own, beside the library's `public` one. `MODE`
holds `stdlib.Ordering.lessThan`, so its type is the library's enum: the declaration the initializer
reached, not whichever `Ordering` the binding's own file declares.
```maxon
// --- file: api/lib.maxon
enum Ordering
	first
	second
end 'Ordering'

function own() returns Ordering
	return Ordering.first
end 'own'

export function ownIsFirst() returns bool
	return match own() 'which'
		first gives true
		second gives false
	end 'which'
end 'ownIsFirst'

export let MODE = stdlib.Ordering.lessThan

// --- file: app/main.maxon
function main() returns ExitCode
	if not api.ownIsFirst() 'ownIsWrong'
		return 2
	end 'ownIsWrong'
	return match api.MODE 'which'
		lessThan gives 7
		equalTo gives 1
		greaterThan gives 3
	end 'which'
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-let-of-a-private-enum-beside-the-librarys-is-refused -->
The pair of the case above: the binding holds the file's own `Ordering`, and the refusal names the
unmarked declaration the initializer reached.
```maxon
// --- file: api/lib.maxon
enum Ordering
	first
	second
end 'Ordering'

export let MODE = Ordering.first

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:12: exported constant 'api.MODE' names unexported enum 'Ordering' in its type
```

<!-- test: a-parameter-naming-the-librarys-type-is-not-judged-as-a-same-named-private-one -->
A function's parameter type is judged by the declaration it names, the same as a binding's type:
`stdlib.Ordering` is the library's `public` enum, and the unmarked `Ordering` beside the
function is another type.
```maxon
// --- file: api/lib.maxon
enum Ordering
	first
	second
end 'Ordering'

function own() returns Ordering
	return Ordering.first
end 'own'

export function ownIsFirst() returns bool
	return match own() 'which'
		first gives true
		second gives false
	end 'which'
end 'ownIsFirst'

export function flip(m stdlib.Ordering) returns stdlib.Ordering
	return match m 'which'
		lessThan gives stdlib.Ordering.greaterThan
		equalTo gives stdlib.Ordering.equalTo
		greaterThan gives stdlib.Ordering.lessThan
	end 'which'
end 'flip'

// --- file: app/main.maxon
function main() returns ExitCode
	if not api.ownIsFirst() 'ownIsWrong'
		return 2
	end 'ownIsWrong'
	return match api.flip(stdlib.Ordering.greaterThan) 'which'
		lessThan gives 7
		equalTo gives 1
		greaterThan gives 3
	end 'which'
end 'main'
```
```exitcode
7
```

<!-- test: equal-tiers-are-legal-for-bindings -->
Equal is enough for a binding too, at both tiers that name a type: unmarked beside unmarked, `public` beside
`public`.
```maxon
// --- file: api/lib.maxon
typealias Slot = int(0 to 100)

public typealias Score = int(0 to 100)

let FIRST = 3 as Slot

public let TOP = 9 as Score

// --- file: api/main.maxon
function main() returns ExitCode
	return (FIRST as ExitCode) + (TOP as ExitCode)
end 'main'
```
```exitcode
12
```

## Every other surface that names a type is judged by its type

A type's members and clauses are part of the surface its tier opens, exactly as a function's signature or a
binding's type is. The refusal is E3167 in the words a function gets, with the noun and the position of the
surface:

| surface | noun | position | its tier |
|---------|------|----------|----------|
| an instance field, by the type it writes or its default gives it | `field` | `in its type` | the field's own modifier, bounded by its type's |
| a union case's payload | `union case` | `in the type of payload 'name'` | the union's |
| a typealias | `typealias` | `in its target` | the alias's |
| an `implements` clause, with its `with` arguments | `type`, `enum` or `union` | `in its implements clause` | the declaration's |
| a `where` constraint | `type` | `in its where clause` | the declaration's |
| an `extends` clause | `interface` | `in its extends clause` | the interface's |

<!-- test: error.an-exported-field-of-a-file-private-enum-type-is-refused -->
A field reachable from outside hands its readers a `Mode` they have no spelling for. The refusal sits at the
type the field names, and the field is called by its qualified name.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export type Holder
	export var mode as Mode

	export static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'

	export function code() returns ExitCode
		return match self.mode 'which'
			fast gives 7
			slow gives 1
		end 'which'
	end 'code'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().code()
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:9:21: exported field 'api.Holder.mode' names unexported enum 'Mode' in its type
```

<!-- test: error.an-exported-field-typed-by-a-tuple-of-a-file-private-alias-is-refused -->
A field's type is judged as a parameter's is, so a tuple spelled over an unmarked alias is refused at the field: the element's alias is a declaration like any other.
```maxon
// --- file: api/lib.maxon
typealias Scores = Array with ExitCode

export type Holder
	export var pair as (Scores, ExitCode)

	export static function create() returns Holder
		return Holder{pair: (Scores.create(0), 7)}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().pair.1
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:13: exported field 'api.Holder.pair' names unexported typealias 'Scores' in its type
```

<!-- test: error.an-exported-field-typed-by-a-tuple-of-a-contested-file-private-alias-is-refused -->
Two files declaring one `Scores` over one instance make it a contested name, and the field is still judged at the alias its own file wrote.
```maxon
// --- file: api/lib.maxon
typealias Scores = Array with ExitCode

export type Holder
	export var pair as (Scores, ExitCode)

	export static function create() returns Holder
		return Holder{pair: (Scores.create(0), 7)}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
typealias Scores = Array with ExitCode

function tally(scores Scores) returns ExitCode
	return try scores.count() as ExitCode otherwise panic("out of range")
end 'tally'

function main() returns ExitCode
	return try tally(Scores.create(0)) + api.Holder.create().pair.1 otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:13: exported field 'api.Holder.pair' names unexported typealias 'Scores' in its type
```

<!-- test: error.an-exported-field-typed-by-a-contested-file-private-generic-alias-is-refused -->
The same contest without a tuple: the field names `Scores` directly, and `Scores` is declared in both files over one instance.
```maxon
// --- file: api/lib.maxon
typealias Scores = Array with ExitCode

export type Holder
	export var scores as Scores

	export static function create() returns Holder
		return Holder{scores: Scores.create(0)}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
typealias Scores = Array with ExitCode

function tally(scores Scores) returns ExitCode
	return try scores.count() as ExitCode otherwise panic("out of range")
end 'tally'

function main() returns ExitCode
	return try tally(Scores.create(0)) + api.Holder.create().scores.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:6:23: exported field 'api.Holder.scores' names unexported typealias 'Scores' in its type
```

<!-- test: error.an-exported-field-typed-by-its-default-over-a-file-private-alias-is-refused -->
A field that writes no type has its default's, so its default is judged as a binding's initializer is, with the alias
it is spelled through. The refusal sits at the field's name, since the field writes no type.
```maxon
// --- file: api/lib.maxon
typealias Scores = Array with ExitCode

enum Mode
	fast
	slow
end 'Mode'

export type Holder
	export var scores = Scores.create(0)
	export var mode = Mode.fast
	export let code = 7 as ExitCode
	var spare = Scores.create(0)

	export static function create() returns Holder
		return Holder{}
	end 'create'

	export function total() returns ExitCode
		return code if spare.isEmpty() else 0
	end 'total'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().total()
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.an-exported-field-typed-by-its-default-over-a-file-private-alias-is-refused.maxon:11:13: exported field 'api.Holder.scores' names unexported typealias 'Scores' in its type
error E3167: api/specs/signature-type-visibility/error.an-exported-field-typed-by-its-default-over-a-file-private-alias-is-refused.maxon:12:13: exported field 'api.Holder.mode' names unexported enum 'Mode' in its type
```

<!-- test: an-unmarked-field-of-an-exported-type-read-in-its-directory-may-name-an-unmarked-enum -->
The field and `Mode` are unmarked, and `Holder` is `export`. `api/other.maxon` reads `mode` from inside `api/`,
and nothing outside `api/` can read it, so nothing outside needs to name `Mode`.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export type Holder
	var mode as Mode

	export static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'
end 'Holder'

// --- file: api/other.maxon
export function modeCode(h Holder) returns ExitCode
	return match h.mode 'which'
		fast gives 7
		slow gives 1
	end 'which'
end 'modeCode'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.modeCode(api.Holder.create())
end 'main'
```
```exitcode
7
```

<!-- test: an-export-field-of-an-unmarked-type-is-bounded-by-the-type -->
The other half of the bound: `Holder` is unmarked, so its `export` field reaches no further than `api/`, and an
unmarked `Mode` is enough.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

type Holder
	export var mode as Mode

	static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'
end 'Holder'

// --- file: api/main.maxon
function main() returns ExitCode
	let h = Holder.create()
	return match h.mode 'which'
		fast gives 7
		slow gives 1
	end 'which'
end 'main'
```
```exitcode
7
```

<!-- test: an-exported-field-of-an-exported-enum-is-legal -->
Equal tiers. The reader names no type, and `Mode` is credited as needed by `mode`, so the unused-export audit
has nothing to say about it.
```maxon
// --- file: api/lib.maxon
export enum Mode
	fast
	slow
end 'Mode'

export type Holder
	export var mode as Mode

	export static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'

	export function code() returns ExitCode
		return match self.mode 'which'
			fast gives 7
			slow gives 1
		end 'which'
	end 'code'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().code()
end 'main'
```
```exitcode
7
```

<!-- test: an-unmarked-field-of-an-exported-type-may-name-a-file-private-enum -->
An unmarked field is visible only inside its type's directory, so no caller outside `api/` can read it and nothing
there is owed a spelling of its type.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export type Holder
	var mode as Mode

	export static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'

	export function code() returns ExitCode
		return match self.mode 'which'
			fast gives 7
			slow gives 1
		end 'which'
	end 'code'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	let h = api.Holder.create()
	return h.code()
end 'main'
```
```exitcode
7
```

<!-- test: an-export-field-of-a-file-private-type-may-name-a-file-private-enum -->
An unmarked type bounds its `export` field to its directory, so the field and the enum sit at one tier.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

type Holder
	export var mode as Mode

	static function create() returns Holder
		return Holder{mode: Mode.fast}
	end 'create'
end 'Holder'

export function code() returns ExitCode
	let h = Holder.create()
	return match h.mode 'which'
		fast gives 7
		slow gives 1
	end 'which'
end 'code'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.code()
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-union-case-payload-of-a-file-private-enum-type-is-refused -->
A payload is read by whoever matches the union, so it is held to the union's tier. The union writes no modifier
on a case, and the refusal sits at the payload's type.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export union Result
	ok(v Mode)
	failed
end 'Result'

export function sample() returns Result
	return Result.ok(Mode.fast)
end 'sample'

// --- file: app/main.maxon
function main() returns ExitCode
	return match api.sample() 'which'
		ok(v) gives 7 if v == v else 0
		failed gives 1
	end 'which'
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:9:7: exported union case 'api.Result.ok' names unexported enum 'Mode' in the type of payload 'v'
```

<!-- test: an-exported-union-case-payload-of-an-exported-enum-is-legal -->
Equal tiers, and `Mode` is named by the payload alone.
```maxon
// --- file: api/lib.maxon
export enum Mode
	fast
	slow
end 'Mode'

export union Result
	ok(v Mode)
	failed
end 'Result'

export function sample() returns Result
	return Result.ok(Mode.fast)
end 'sample'

// --- file: app/main.maxon
function main() returns ExitCode
	return match api.sample() 'which'
		ok(v) gives 7 if v == v else 0
		failed gives 1
	end 'which'
end 'main'
```
```exitcode
7
```

<!-- test: a-file-private-union-case-payload-may-name-a-file-private-enum -->
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

union Result
	ok(v Mode)
	failed
end 'Result'

export function code() returns ExitCode
	return match Result.ok(Mode.fast) 'which'
		ok(v) gives 7 if v == v else 0
		failed gives 1
	end 'which'
end 'code'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.code()
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-generic-alias-over-a-file-private-enum-is-refused -->
An alias is nameable wherever its tier reaches, and so is what it stands for. The refusal sits at the alias NAME.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export typealias ModeArray = Array with Mode

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:18: exported typealias 'api.ModeArray' names unexported enum 'Mode' in its target
```

<!-- test: error.an-exported-function-alias-over-a-file-private-enum-is-refused -->
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export typealias Chooser = function(Mode) returns ExitCode

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.an-exported-function-alias-over-a-file-private-enum-is-refused.maxon:8:18: exported typealias 'api.Chooser' names unexported enum 'Mode' in its parameter 1
```

<!-- test: error.an-exported-tuple-alias-over-a-file-private-enum-is-refused -->
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export typealias ModePair = (Mode, Mode)

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:18: exported typealias 'api.ModePair' names unexported enum 'Mode' in its target
```

<!-- test: an-exported-generic-alias-over-an-exported-enum-is-legal -->
Equal tiers; `Mode` is named by the alias alone, which the reader uses.
```maxon
// --- file: api/lib.maxon
export enum Mode
	fast
	slow
end 'Mode'

export typealias ModeArray = Array with Mode

// --- file: app/main.maxon
function main() returns ExitCode
	let modes = api.ModeArray.create(0)
	return try (modes.count() as ExitCode) + 7 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: an-unmarked-alias-over-an-unmarked-enum-read-in-its-directory-is-legal -->
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

typealias ModeArray = Array with Mode

// --- file: api/main.maxon
function main() returns ExitCode
	let modes = ModeArray.create(0)
	return try (modes.count() as ExitCode) + 7 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-file-private-alias-over-a-file-private-enum-is-legal -->
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

typealias ModeArray = Array with Mode

export function code() returns ExitCode
	let modes = ModeArray.create(0)
	return try (modes.count() as ExitCode) + 7 otherwise panic("out of range")
end 'code'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.code()
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-type-implementing-a-file-private-interface-is-refused -->
Whoever can name `Holder` can ask what it implements. The refusal sits at the type NAME.
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

export type Holder implements Marker
	export function code() returns ExitCode
		return 7
	end 'code'

	export static function create() returns Holder
		return Holder{}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().code()
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:13: exported type 'api.Holder' names unexported interface 'Marker' in its implements clause
```

<!-- test: error.an-exported-type-binding-a-file-private-enum-in-its-implements-clause-is-refused -->
The `with` arguments of a conformance are named types of the declaration.
```maxon
// --- file: api/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export interface Source uses Element
	function next() returns Element
end 'Source'

export type Holder implements Source with Mode
	function next() returns Mode
		return Mode.fast
	end 'next'

	export static function create() returns Holder
		return Holder{}
	end 'create'

	export function code() returns ExitCode
		return match self.next() 'which'
			fast gives 7
			slow gives 1
		end 'which'
	end 'code'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().code()
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:12:13: exported type 'api.Holder' names unexported enum 'Mode' in its implements clause
```

<!-- test: error.an-exported-enum-implementing-a-file-private-interface-is-refused -->
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

export enum Mode implements Marker
	fast
	slow

	export function code() returns ExitCode
		return 7
	end 'code'
end 'Mode'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Mode.fast.code()
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:13: exported enum 'api.Mode' names unexported interface 'Marker' in its implements clause
```

<!-- test: error.an-exported-type-constrained-by-a-file-private-interface-is-refused -->
A `where` constraint is a requirement every user of `Box` has to satisfy, so the interface it names has to be
nameable wherever `Box` is.
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

export type Box uses T where T implements Marker
	let item as T

	export static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:13: exported type 'api.Box' names unexported interface 'Marker' in its where clause
```

<!-- test: error.an-exported-interface-extending-a-file-private-interface-is-refused -->
```maxon
// --- file: api/lib.maxon
interface Inner
	function code() returns ExitCode
end 'Inner'

export interface Outer extends Inner
	function more() returns ExitCode
end 'Outer'

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:18: exported interface 'api.Outer' names unexported interface 'Inner' in its extends clause
```

<!-- test: an-exported-type-implementing-an-exported-interface-is-legal -->
Equal tiers, and the interface is named by the clause and by the reader.
```maxon
// --- file: api/lib.maxon
export interface Marker
	function code() returns ExitCode
end 'Marker'

export type Holder implements Marker
	export function code() returns ExitCode
		return 7
	end 'code'

	export static function create() returns Holder
		return Holder{}
	end 'create'
end 'Holder'

// --- file: app/main.maxon
function report(m api.Marker) returns ExitCode
	return m.code()
end 'report'

function main() returns ExitCode
	return report(api.Holder.create())
end 'main'
```
```exitcode
7
```

<!-- test: an-exported-type-implementing-with-an-exported-enum-is-legal -->
```maxon
// --- file: api/lib.maxon
export enum Mode
	fast
	slow
end 'Mode'

export interface Source uses Element
	function next() returns Element
end 'Source'

export type Holder implements Source with Mode
	function next() returns Mode
		return Mode.fast
	end 'next'

	export static function create() returns Holder
		return Holder{}
	end 'create'

	export function code() returns ExitCode
		return match self.next() 'which'
			fast gives 7
			slow gives 1
		end 'which'
	end 'code'
end 'Holder'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Holder.create().code()
end 'main'
```
```exitcode
7
```

<!-- test: a-file-private-type-may-implement-a-file-private-interface -->
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

type Holder implements Marker
	function code() returns ExitCode
		return 7
	end 'code'

	static function create() returns Holder
		return Holder{}
	end 'create'
end 'Holder'

export function code() returns ExitCode
	return Holder.create().code()
end 'code'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.code()
end 'main'
```
```exitcode
7
```

<!-- test: an-exported-type-constrained-by-an-exported-interface-is-legal -->
```maxon
// --- file: api/lib.maxon
export interface Marker
	function code() returns ExitCode
end 'Marker'

export type Box uses T where T implements Marker
	let item as T

	export function run() returns ExitCode
		return self.item.code()
	end 'run'

	export static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

// --- file: app/main.maxon
type Item implements api.Marker
	function code() returns ExitCode
		return 7
	end 'code'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Item'

typealias ItemBox = api.Box with Item

function main() returns ExitCode
	return ItemBox.create(Item.create()).run()
end 'main'
```
```exitcode
7
```
<!-- test: an-exported-interface-extending-an-exported-interface-is-legal -->
```maxon
// --- file: api/lib.maxon
export interface Inner
	function code() returns ExitCode
end 'Inner'

export interface Outer extends Inner
	function more() returns ExitCode
end 'Outer'

// --- file: app/main.maxon
type Impl implements api.Outer
	static function create() returns Self
		return Self{}
	end 'create'

	export function code() returns ExitCode
		return 3
	end 'code'

	export function more() returns ExitCode
		return 4
	end 'more'
end 'Impl'

function use(o api.Outer) returns ExitCode
	return try o.code() + o.more() otherwise panic("out of range")
end 'use'

function main() returns ExitCode
	return use(Impl.create())
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-enum-backed-by-a-file-private-record-is-refused -->
A struct-backed enum hands out its record through `rawValue`, so the record is part of the enum's surface and
is held to the enum's tier. The refusal sits at the enum NAME.
```maxon
// --- file: api/lib.maxon
type OpMeta
	export let latency as ExitCode
end 'OpMeta'

export enum Instruction
	add = OpMeta{latency: 1}
	load = OpMeta{latency: 4}
end 'Instruction'

export function latency(op Instruction) returns ExitCode
	return op.rawValue.latency
end 'latency'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.latency(api.Instruction.load)
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:13: exported enum 'api.Instruction' names unexported type 'OpMeta' in its backing record
```

<!-- test: an-exported-enum-backed-by-an-exported-record-is-legal -->
Equal tiers, and `OpMeta` is named by the enum's backing alone.
```maxon
// --- file: api/lib.maxon
export type OpMeta
	export let latency as ExitCode
end 'OpMeta'

export enum Instruction
	add = OpMeta{latency: 1}
	load = OpMeta{latency: 4}
end 'Instruction'

export function latency(op Instruction) returns ExitCode
	return op.rawValue.latency
end 'latency'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.latency(api.Instruction.load)
end 'main'
```
```exitcode
4
```

<!-- test: error.an-exported-alias-over-a-file-private-services-handle-is-refused -->
A service's handle is the service's own tier, so an alias naming `Worker.handle` names `Worker`.
```maxon
// --- file: api/lib.maxon
service Worker
	static function create() returns Self
		return Self{}
	end 'create'

	export function run() returns ExitCode
		return 7
	end 'run'
end 'Worker'

export typealias WorkerArray = Array with Worker.handle

export function start() returns ExitCode
	let h = spawn Worker.create()
	let result = try await h.run() otherwise 0
	h.handle.shutdown()
	h.wait()
	return result
end 'start'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.start()
end 'main'
```
```maxoncstderr
error E3167: api/specs/signature-type-visibility/error.an-exported-alias-over-a-file-private-services-handle-is-refused.maxon:13:18: exported typealias 'api.WorkerArray' names unexported service 'Worker' in its target
```

<!-- test: an-exported-alias-over-an-exported-services-handle-credits-the-service -->
The control, and the reason the demand is filed against `Worker` and not against its `handle`: nothing outside
`api/lib.maxon` names `Worker`, and the audit would call it unused if the alias's demand did not reach it.
```maxon
// --- file: api/lib.maxon
export service Worker
	static function create() returns Self
		return Self{}
	end 'create'

	export function run() returns ExitCode
		return 7
	end 'run'
end 'Worker'

export typealias WorkerArray = Array with Worker.handle

export function start() returns ExitCode
	let h = spawn Worker.create()
	let result = try await h.run() otherwise 0
	h.handle.shutdown()
	h.wait()
	return result
end 'start'

// --- file: app/main.maxon
function main() returns ExitCode
	let workers = api.WorkerArray.create(0)
	return try api.start() + (workers.count() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-type-reached-only-through-a-chain-of-aliases-is-credited -->
⭐ **A DEMAND IS CREDITED THROUGH A DEMANDER THAT IS ITSELF ONLY CREDITED.** The reader names `ItemRows` and
nothing else. `ItemRows` demands `ItemArray` at `export`, and `ItemArray` demands `Item` at `export`; neither
is named outside `api/lib.maxon`, and neither is unused.
```maxon
// --- file: api/lib.maxon
export type Item
	export let n as ExitCode

	export static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

export typealias ItemArray = Array with Item

export typealias ItemRows = Array with ItemArray

export function seed() returns ExitCode
	return Item.create(7).n
end 'seed'

// --- file: app/main.maxon
function main() returns ExitCode
	let rows = api.ItemRows.create(0)
	return try api.seed() + (rows.count() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-type-reached-only-through-a-chain-of-fields-is-credited -->
The reader names `Root` and nothing else. `Root.middle` demands `Middle` at `export`, and `Middle.leaf` demands
`Leaf` at `export`. `Leaf` and `Middle` are declared before the types whose fields name them.
```maxon
// --- file: api/lib.maxon
export type Leaf
	export let n as ExitCode

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'
end 'Leaf'

export type Middle
	export let leaf as Leaf

	static function create(leaf Leaf) returns Self
		return Self{leaf: leaf.clone()}
	end 'create'
end 'Middle'

export type Root
	export let middle as Middle

	export static function make() returns Root
		return Root{middle: Middle.create(Leaf.create(7))}
	end 'make'

	export function total() returns ExitCode
		return self.middle.leaf.n
	end 'total'
end 'Root'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Root.make().total()
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-generic-function-constrained-by-a-file-private-interface-is-refused -->
A generic function's `where` constraint is a requirement every caller has to meet, so the interface it names is
held to the function's tier. The refusal sits at the function name.
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

export function bigger(a T, b T) uses T returns T where T implements Marker
	return a if a.code() > b.code() else b
end 'bigger'

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:7:17: exported function 'api.bigger' names unexported interface 'Marker' in its where clause
```

<!-- test: an-exported-generic-function-constrained-by-an-exported-interface-is-legal -->
```maxon
// --- file: api/lib.maxon
export interface Marker
	function code() returns ExitCode
end 'Marker'

export function bigger(a T, b T) uses T returns T where T implements Marker and Copyable
	return a.clone() if a.code() > b.code() else b.clone()
end 'bigger'

// --- file: app/main.maxon
type Item implements api.Marker
	let n as ExitCode

	function code() returns ExitCode
		return self.n
	end 'code'

	static function create(n ExitCode) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

function main() returns ExitCode
	return api.bigger(Item.create(3), b: Item.create(7)).code()
end 'main'
```
```exitcode
7
```

<!-- test: error.an-exported-extension-method-constrained-by-a-file-private-interface-is-refused -->
The conditional extension's `where` clause is part of every method's contract: only a conformer of `Marker` has
the method, so whoever can call it has to be able to name `Marker`.
```maxon
// --- file: api/lib.maxon
interface Marker
	function code() returns ExitCode
end 'Marker'

extension Array where Element implements Marker
	export function total() returns ExitCode
		var sum = 0 as ExitCode
		for item in self 'each'
			sum = sum + item.code()
		end 'each'
		return sum
	end 'total'
end 'Array'

// --- file: app/main.maxon
function main() returns ExitCode
	return 7
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:8:18: exported function 'api.Array.total' names unexported interface 'Marker' in its where clause
```
