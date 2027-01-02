# Handover of #1274 (`maxon-dev compare`): never to be landed

This branch is main at 49eb0d0c with this file alone. Start the code from `origin/main`.

## Done, all on main

- 517d3d56, 2a47ef91: two timing tests of the red set.
- 41f195fc: `maxon-dev compare` with the generator of ownership.
- 10ef4c97: the generator of ranges.
- 4b927f53: a range state whose relations contradict a test is dead (a soundness rule, NOT YET REVIEWED).
- 0d9d19b0: the red that 4b927f53 made in driver/rangesteps.maxtest, and the test of relations that go round.
- 49eb0d0c: the generator of generic types.

## Left

1. The fourth generator, of brands and interfaces: nothing written, the design and the probes are below.
   It lands with `gate land --earlier`, or as the task's last landing.
2. One adversarial review by a fresh agent, given the diff and the code only, over all the commits above and the fourth generator.
   Its weight lies on 4b927f53 (`States.relate` in check/places.maxon): ways a live path could be judged dead. Each program it
   writes lands as a spec case, and a hole it finds is fixed in the change.
3. About 2,000 seeds of each of the four generators, clean compiler against itself, 0 findings.
4. Mend docs/LANGUAGE_REFERENCE.md: `Array with Named` is said to be E2015 ("A container element at an interface type"), which the
   compiler, SUBSET.md, DIFFERENCES.md and the specs allow; the reason given for a constant of an interface's type is stale the same way.
   Confirm each sentence by a probe, and read the sentence after it (an associated type bound to an interface) too.
5. The last landing: `gate land --completes=517d3d56,2a47ef91,41f195fc,10ef4c97,4b927f53,0d9d19b0,49eb0d0c` (with the fourth
   generator's commit where it landed before), the commit saying `Fixes #1274`. `npm ci` in website/ and vscode-extension/ first.
6. After it: delete the branches wip/1111, wip/1111-compare and wip/1111-handover of origin, and the task's worktrees.

Known and ruled: functions of hundreds of locals all related take about a third longer to check since 4b927f53; it stays. Not looked
into: the `cyclic` shape of the range steps takes 6 to 9% more steps since then, at the same growth.

---

## Handover: compare's generator of brands and interfaces (#1274)

Paused on the coordinator's word, before any source was written.

### State

- Tree: the task's worktree, branch `wip/1111-interfaces`, level with
  `origin/main` at `49eb0d0c3a` (the generics generator). `git status` is clean: no source change, no commit.
- `./tools/gate.sh build --dev` there said both `maxon-bin/.maxon/maxon` and `maxon-dev` were already built from these
  sources (exit 0). They are the clean compilers for probes, baselines and planted-fault comparisons.
- No process of mine is running.

### The task

- Write the fourth and last generator of `maxon-dev compare`, `--generator=interfaces`:
  `maxon-bin/dev/fuzz/compareinterfaces.maxon` with its library `compareinterfaces.txt` (another single word only if
  that one clashes), beside ownership, ranges and generics.
- About half of the programs are written to be accepted and half with one rule broken, by a closed enum of breaks as
  `BoundedBreak` is. Name every rule the brand and interface sections refuse by; cover each that a generator can hold
  and list those left out with the reason. Do not repeat what generics covers (it writes no brand, no interface value).
- Done means: seeds 1-500 through `compare` with one clean compiler as both sides, 0 findings on the final code; three
  planted checker faults (one of brands, one of interface values, one of conformance or requirements), each found by
  `compare` itself, with lowest seed, exit code and finding line (planted compilers under `temp/1111/` or an own
  worktree; a fault as a real change would make it: a check left out for one way in, two cases taken for one); a sample
  case in `maxon-bin/dev/fuzzsamples.maxtest`, that file's tests passing by `--filter` with its full path;
  `docs/COMPILER.md` and `docs/MAXON_DEV.md` say what it writes; shared helpers move to `comparewriter.maxon`, never
  copied, and seeds 1-400 of the three siblings give byte-identical programs; `gate generate`, `fmt --check`,
  `lint maxon-bin --tests --program=dev`, `test maxon-bin/resolve --filter=layers.maxtest`, `gate waits`, `dupes` and
  `site` pass; one commit on origin/main, "Part of #1274.", last line exactly
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`, no push, no landing; nothing names a session, machine or
  account.
- A difference between the generator and the compiler is decided by the language reference. A compiler defect is
  never steered round: send it to "main" at once with the smallest program. No whole suite, no `gate check`, no
  `selftime`, no `git stash`. `TMPDIR=<a temporary directory>`, `MAXON_RUN_CACHE_ROOT=off`, stdin from `/dev/null`.

### Where things are (paths in the tree)

- `maxon-bin/dev/compare.maxon:32-49`: `enum CompareGenerator`, `libraryFile()`, `drawn(seed, library)`. A fourth
  member is all the registration there is. The generator of a seed is the seed modulo the count of members.
- `maxon-bin/dev/fuzz/comparewriter.maxon`: `ComparedWriter` (`rulesMet`, `takeChance`, `program(library)`),
  `ComparedChances.takes(rule)`, `writtenTwice(seed, library, counting, breaking)`, `ComparedNames.fresh`,
  `DrawnStatement`, `drawnStatement`, `drawnFrom`, `interpolated`, `reported`, `printedAs`, `labelledElse`.
  `chosen` is in `ownedcalls.maxon`; `block`/`indented` in `waits.maxon`; `labelled` in `ownership.maxon`; `inQuotes`
  in `modules.maxon`; `programText(library, body)` in `shapes.maxon`; keyword spellings in `keywords.maxon`.
- `maxon-bin/dev/fuzz/comparegenerics.maxon` is the model: `BoundedWriter.declare/put`, lawful code first, then
  `breaks()` offering each rule one chance (`possible(rule)` and `broken(rule)`, both exhaustive matches).
- `maxon-bin/dev/fuzz/repair.maxon` removes the statement, block or arm that the first error names, so write one
  statement a line and close blocks with `end 'label'`.
- `maxon-bin/dev/fuzz/brands.maxon` (older lane, `fuzz --brands`) already walks many doors of E3005 and E2028.
- `maxon-bin/dev/fuzzsamples.maxtest:117` (`comparedGenericSampleSeeds`), `:464-490` (`requireComparedAsWritten` and
  one test per generator).
- `docs/COMPILER.md:787-816` (compare's generators; `:816` "To add a generator"), `:2601` (the `dev.fuzz` row lists
  compare's files). `docs/MAXON_DEV.md:16` lists the values of `--generator`.
- The generics commit also added rows to `tools/dupes/maxon-bin.txt` (parallel accessors of one writer) and moved one
  row of `cross-tree.txt`; expect the same from `gate dupes`.

### Rules learned

`docs/LANGUAGE_REFERENCE.md` (LR), `docs/SUBSET.md` (SS), `docs/DIFFERENCES.md` (DF).

- LR 1330-1460 brands. An alias of a generic instance or of a function type is a brand: E3005 into another brand's
  place until `as`; `return` re-brands. A type written with arguments carries their brands. A bound, a conformance
  head, an `extends` and a place of an interface carry the brands they write; the conformer has the head's brand. A
  headless `[...]` literal carries none; `Alias from` does. An unbranded `var` takes the first brand stored. A literal
  passed to an array or map parameter has each element held. Comparing two brands is E3005. A function value or
  closure has no brand; written closure params/result do (LR 1376-1378). A function alias inside a type body is
  unbranded. Casting to another instance is E3131. An error keeps its `throws` brand: `throw` of another is E3005, a
  `try` passing it on E3059, a `try` block naming it E3991. A member seen through an instance carries its brands.
- SS ~1350 function brands (conditional of two is E2028); SS ~1364 instance brands (conditional E2028, match arms
  E3005, `otherwise` E3059); SS ~1397 members; SS 1464 a typealias nested in a type brands only a field declared with
  it.
- LR 1947: a requirement naming `Self` (or static) makes the interface a bound only, E3905 as a value's type.
- LR 1977-1993: conformance. Missing or mistyped method E3016 (brand, convention, static-ness count); a method with
  its own type parameters meets none; through a value or bound each argument is held to the requirement's type.
- LR 2025-2028: an extension's method is reached on the type, on interfaces it implements, on the bound, or on the
  interface a value is held as.
- LR 2453-2520 associated types and `Source with X` value types. LR 2585-2605 interface extensions (`static let` is
  E2015; LR 2600 parent extensions apply to conformers of a derived interface).
- LR 9756+ destructors are `function close(destructs self)`; such a value goes in no interface value (E3919).
- SS 2062-2183 interface values: owns its value and moves; a borrowed one is E3900; `let` parameter is lent; `mutates`
  parameter takes only an interface value; mutating through a `let` is E2013; not compared (E3005); not put into
  another interface's value even one it extends (E3005; cast E3009); `x as Square` consumes on success only, needs
  `try` (E3057), a type not implementing is E3009; `clone()` needs `extends Copyable` (E3918) and then every
  implementer must be Copyable; a float cannot be put in one (SS) though the probe accepted `extension float`; a
  constant of interface type is E2015; bare associated interface calls only requirements naming none (E3120); a
  value meets a bound of its own interface only (E3017).
- DF 884-935: interface values are one word here, so containers, tuples, function types and results may hold them.

### Doc defect found (not a compiler defect; fix in this change's commit)

`docs/LANGUAGE_REFERENCE.md:2268` says a container element at an interface type (`Array with Named`) is E2015. The
compiler accepts it, SS's interface-value example and DF 884-895 say it is allowed, and `specs/arrays.md`,
`tests/run/interface-values.maxon` and others rely on it. The line is left over from when a value was two words.
LR ~4052 gives the same stale reason ("two addresses") for E2015 of a constant.

### Design settled on (none of it written)

Name: member `interfaces`, export `generateConformed` or similar in `compareinterfaces.maxon`.

Library text: `typealias Num = int(0 to 1000000)`, a small record, generic `Crate uses T` (record), `Pick uses T`
(union), `Twin uses A, B`, and one generic type with a typealias inside its body.

A program draws:

- Brand families, two or more brands each: arrays (of Num, String, a record), maps, `Crate`/`Pick` instances, `Twin`
  with its arguments swapped, `Array with <brand>` rows, function types of one shape. Each brand has a maker
  (`returns B`) and a user (parameter `B`).
- Brand statements: bind, pass, `as`, a function that re-brands by `return`, field construct/store, payload and match
  binding, tuple and destructuring, push/literal/get/for/if try, unbranded `var`, merges of one brand or brand and
  none, capture, closure with written params, compare of one brand, inferred generic call, member through an
  instance, module and static `let`, `async`/`await`.
- Interfaces: some extending others, requirements of kinds plain, parameter, brand parameter, brand result,
  `mutates self`, associated result or parameter, `Self` operand, static; extension defaults, one a conformer
  overrides; a conditional interface extension and a conditional conformance.
- Conformers: records, unions, `extension int` and `extension String` (the "numbers"), in the head or by extension.
- Values: parameters, results with `return match`, fields, payloads, `Array with I`, map values, calls, recovery,
  mutation through a `var`, `consumes`, clone of a Copyable interface.
- Both: `implements Source with B`, two typealiases of one head, bounds `Source with B` and `Source with T`,
  `extends Source with B`, requirements naming brands.

The closed enum of breaks (each writes a fragment after the lawful code, its door drawn inside):

- Brands: brandPassed, brandStored, brandPayload, brandElement (push, literal, `Alias from`), brandVarKept,
  brandConditional (E2028), brandArm, brandFallback (E3059), brandCompared, brandClosureParameter, brandMember,
  brandArgument (instance of another brand, Twin's order), brandFunction, brandThrown, brandPassedOn (E3059),
  containerCast (E3131). E3005 where no code is given.
- Conformance: requirementMissing, inheritedMissing, resultMistyped, parameterMistyped, requirementBrand,
  conventionMistyped (mutates, consumes, static), methodGeneric, methodNarrowed (`where` on the method) - all E3016;
  interfaceUnknown (E3015), bindingCount (E2056), bindingUnwanted (E2055), conformedTwice (E3941), addedTwice
  (E3942), extendsCycle (E3091), implementerNotCopyable (E3918).
- Values: strangerBoxed, otherBindingBoxed (E3005, or E3127 from a non-brand binding), valueIntoOther,
  recoveredWithoutTry (E3057), recoveredStranger (E3009), castBetween (E3009), valuesCompared, valueMatched,
  selfAsValue and staticAsValue (E3905), unboundAssociated (E3120), methodNotGiven (E3004), movedInto (E3102),
  borrowedBoxed (E3900), clonedUncopyable (E3918), mutatedLet (E2013), destructorBoxed (E3919), extensionStatic
  (E2015).
- Bounds: boundNotMet (E3017), valueMeetsParentBound (E3017), boundBrand, boundBinding (E3133), inferredBrand,
  requirementArgumentBrand, requirementResultBrand, extensionMemberBrand, conditionalUnmet (E4006),
  staticThroughParameter (E3116), instanceThroughType (E2073), requirementAsValue (E2078), requirementsAmbiguous
  (E3114).
- Not yet decided (probe first, cover or list with a reason): E2061/E2062 (bare `int`/`float` as a binding), E3126
  (associated type held at an interface), E3995 (one interface at two bindings), E3180, E3130, interpolating a value
  whose interface has no `toString` (E3016), E9000 (built-in method requirement in a value). Likely left out:
  E3221/E3217 (services and handles, another lane's ground), promises in values.

Moves to `comparewriter.maxon` (only those the new writer calls): the declaration/body buffers of
`BoundedWriter.declare/put` with the final assembly by `programText`, and whichever of generics' `typeBlock`,
`argumentList`, `whereClause` fit. Capture the siblings' programs BEFORE touching shared code: a script running
`maxon-bin/.maxon/maxon-dev compare --generator=<g> --seed=<n> --dump` for seeds 1-400 of `ownership`, `ranges` and
`generics` into one file each, then diff after.

### Probes

Each was one file checked alone with `maxon check main.maxon` in a fresh directory.

#### Lawful interface program (accepted; a template for the writer)

```maxon
typealias Num = int(0 to 1000000)

typealias A1 = Array with Num

typealias A2 = Array with Num

interface Shape
	function area() returns Num
end 'Shape'

interface Named extends Shape
	function name() returns String
end 'Named'

interface Grows
	function grow(mutates self, by Num)
	function size() returns Num
end 'Grows'

interface Source uses Item
	function give() returns Item
	function weigh(x Item) returns Num
	function count() returns Num
end 'Source'

interface Feeds
	function feed(x A1) returns A2
end 'Feeds'

interface Alike
	function alike(other Self) returns bool
end 'Alike'

interface Made
	static function made(n Num) returns Self
end 'Made'

extension Shape
	function twice() returns Num
		return try self.area() + self.area() otherwise 0
	end 'twice'
end 'Shape'

typealias NumSource = Source with Num

typealias LeftSource = Source with A1

typealias Age = int(0 to 150)

extension int implements Shape
	function area() returns Num
		return try self as Num otherwise 0
	end 'area'
end 'int'

type Square implements Named
	export var side as Num

	static function create(side Num) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Num
		return side
	end 'area'

	function name() returns String
		return "square"
	end 'name'
end 'Square'

union Dot implements Shape
	at(x Num)
	origin

	function area() returns Num
		return 1
	end 'area'
end 'Dot'

type Plain
	export var held as Num

	static function create(held Num) returns Self
		return Self{held: held}
	end 'create'
end 'Plain'

extension Plain implements Grows
	function grow(mutates self, by Num)
		self.held = by
	end 'grow'

	function size() returns Num
		return self.held
	end 'size'
end 'Plain'

type Lefty implements Source with A1
	export var base as Num

	static function create(base Num) returns Self
		return Self{base: base}
	end 'create'

	function give() returns A1
		return A1 from [self.base]
	end 'give'

	function weigh(x A1) returns Num
		return 1
	end 'weigh'

	function count() returns Num
		return self.base
	end 'count'
end 'Lefty'

type Feeder implements Feeds
	export var base as Num

	static function create(base Num) returns Self
		return Self{base: base}
	end 'create'

	function feed(x A1) returns A2
		return x.clone() as A2
	end 'feed'
end 'Feeder'

type Keeper uses T implements Source with T where T implements Cloneable
	export var held as T

	static function create(consumes held T) returns Self
		return Self{held: held}
	end 'create'

	function give() returns T
		return self.held.clone()
	end 'give'

	function weigh(x T) returns Num
		return 1
	end 'weigh'

	function count() returns Num
		return 1
	end 'count'
end 'Keeper'

typealias KeeperA1 = Keeper with A1

function pick(n Num) returns Shape
	return match n 'm'
		0 gives Square.create(1)
		1 gives Dot.origin
		default gives 5 as Age
	end 'm'
end 'pick'

function areaOf(s Shape) returns Num
	return s.area()
end 'areaOf'

function bound(s S) uses S returns Num where S implements Source with A1
	let v = s.give()
	return try v.get(0) otherwise 0
end 'bound'

function nameBound(s S) uses S returns Num where S implements Named
	return s.area()
end 'nameBound'

function viaLeft(s LeftSource) returns Num
	return s.weigh(s.give())
end 'viaLeft'

function countOf(s Source) returns Num
	return s.count()
end 'countOf'

function feedIt(f Feeds, x A1) returns A2
	return f.feed(x)
end 'feedIt'

function wantA2(x A2) returns Num
	return 1
end 'wantA2'

function main() returns ExitCode
	var s = pick(1)
	let n = areaOf(s)
	let t = Square.create(2)
	print("{n} {areaOf(t)} {areaOf(3 as Age)} {areaOf(Dot.at(1))}\n")
	print("{t.twice()} {s.twice()} {nameBound(t)}\n")
	var g = Plain.create(1) as Grows
	g.grow(4)
	print("{g.size()}\n")
	let l = Lefty.create(2)
	print("{bound(l)} {viaLeft(l)} {countOf(l)}\n")
	let k = KeeperA1.create(A1 from [1 as Num])
	print("{bound(k)} {viaLeft(k)}\n")
	print("{wantA2(feedIt(Feeder.create(1), x: A1 from [1 as Num]))}\n")
	var back = try s as Square otherwise panic("p")
	print("{back.side}\n")
	let shapes = [Square.create(1) as Shape, Dot.origin as Shape]
	for each in shapes 'e'
		print("{each.area()}\n")
	end 'e'
	return 0
end 'main'
```

#### Also accepted (lawful)

- `Array with Shape` (push of records, unions, `3 as Age`; `for`), `Holder uses T` at `Shape`, a payload `one(s Shape)`,
  `Map with (String, Shape)`.
- `typealias SA = Source with A1` / `SB = Source with A1`: a type `implements SA` meets `SB` as place and bound;
  `a as SB` of an `SA` value.
- `interface Sub extends Source with A1`; `interface Sub uses Item extends Source with Item` bound `with A1`.
- `interface Dup extends Copyable` with `clone()` of its value; `extension String implements Shape` with `"ab"` in a
  `Shape`; `extension float implements Shape` with `1.5`.
- `try s as Age otherwise 0` of a `Shape` value holding an int; `try s as String otherwise "no"`.
- A conformer's own `twice` of another result type than the extension's; extensions of `Named` and of its parent
  both adding `twice` (the derived one wins).
- `both(s S, v T) uses S, T where S implements Source with T` with `v` of the head's brand or `[1 as Num]`.
- `function() returns A2 gives madeA1()` (a closure's `gives` re-brands, as `return` does).
- `either(a T, b T) uses T` with two brands; a literal `[madeA1(), madeA2()]` or a map literal of the two (the
  elements then go to a place of either brand: draw no such literal).
- A conformer's second parameter named otherwise than the requirement's (`mix(a, c)` for `mix(a, b)`), and a first
  one likewise. No rule refuses it; draw no such break.
- `let` interface value: recovery failure leaves it usable in the `otherwise`.

#### Refused, as expected (break probes)

- Brands, E3005: argument (`N2` where `Array with A1` is written), headed literal at an argument and a parameter
  default, `push`, headed-literal element, map literal value, field store, payload, record factory through an instance,
  tuple (written and through a typealias), `Twin`-like order, `==` of two brands, closure written parameter (call by
  name, immediately, through a second `let`, and in the body), unbranded `var` kept, `var x as A1` then store or use,
  `static let`, module `let`, capture, destructured item, `for` and `if try` names, member field, result, tuple item,
  error payload read through an instance, `Self` result of another instance, `await` result, kept promise, `Promise
  with A1` parameter, `throw` of another instance, function alias `F1` into `F2`, `Map with (String, A2)` parameter.
  E2028: conditional. E3005: match arms. E3059: `otherwise`, `try` passing on. E3131: `Array with Byte` cast.
- Conformance E3016: missing (head, extension, inherited "from Shape"), result, result by another alias of one range,
  parameter, brand parameter, brand result, brand from a head's `with`, `consumes`, `mutates self`, static, a method
  with its own type parameter, a method with a `where` on the type's parameter, brand in `extends Source with A1`.
- E3015 unknown interface; E2056 `with` missing or two; E2055 `with` on a plain one; E3941 two extensions, or head and
  extension, and two conditional ones; E3942 two extensions of unrelated interfaces; E3091 cycle; E3114 two bounds
  declaring one name; E3918 a Copyable interface's implementer holding a promise.
- Values: E3005 non-conformer at an argument, element, field store; `1` for `Source`; other associated binding
  (`'KeeperA2' implements 'Source with A2', where 'LeftSource' is wanted`), also an `SA` value where `SB` is wanted and
  a `LeftSource` where `RightSource`; `Named` value into `Shape`; compare; `match`; conditional of a `LeftSource` and a
  conformer of the other brand is E2028. E3127 `Keeper with Num` where `LeftSource`. E3009 cast between interfaces,
  recovery as a non-implementer. E3057 recovery without `try`. E3905 `Self` or static interface as a parameter type.
  E3120 bare `Source` calling `give`. E3004 a method the interface does not give. E3102 used after boxing, after
  recovery, after `consumes`. E3900 borrowed into a returned value. E3918 clone without Copyable. E2013 mutation
  through a `let`, a `let` parameter, a `let` field, and passing a `let` to `mutates`. E2015 `static let` in an
  interface extension. E3016 interpolating a `Shape` value.
- Bounds: E3017 non-implementer, `Named` value for a `Shape` bound, and `s.twice()` (an extension of `Shape`) on a
  `Named` value (`the interface value type 'Named' must be Shape for 'Self'`): SS says a value meets its own
  interface's bounds alone, LR does not say otherwise for values, so draw no parent-extension call on a derived value.
  E3005 bound brand; E3133 bound binding; E3005 inferred `T` of another brand; E3005 result or argument brand through a
  value, a bound and an extension member. E4006 conditional interface extension on a binding that does not meet it.
  E2078 naming a static requirement through `T`; E3116 calling it through `T`; E2073 instance requirement through `T`.

#### Not probed

Destructor value in an interface value and in a Copyable interface (my two tries used a wrong spelling; it is
`function close(destructs self)`), E2061/E2062, E3126, E3995, E3180, E3130, E3991, E9000, `consumes self` requirements,
aliases declared inside a generic type.

#### Syntax traps met

A typealias cannot be extended (E2015); extend the type or the primitive. A type is constructed only by its own
methods (E3076). A local or parameter may not shadow a field of `self` (E3006). A `typealias` cannot stand in a body.
A call writes no `mutates`. `count()` is a `Count`, not a `Num`.

### Next

1. Capture the siblings' 400 seeds each with the clean `maxon-dev`.
2. Probe the "not probed" list.
3. Write `compareinterfaces.maxon` and `.txt` to the design above; register in `compare.maxon`.
4. Loop: `compare --generator=interfaces` clean against itself over seeds 1-500 until 0 findings.
5. The three planted faults; the sample test; docs (with the LR:2268 fix); the gate steps; one commit.
