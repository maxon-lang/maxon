# Handover of task 1091 (maxon-lang/maxon#723, `ast.noType` in the checker)

Never land this file. The plan is the wiki page `Design-no-reserved-ids-left`, part "What is left of `ast.noType`".

## On main (all landed `--earlier`)

| commits | what |
|---|---|
| 8e48af38 | section 7's free parameters |
| cd149aa2 | the lists of type arguments (`check.FixedArg`) |
| 4c210f17 046e8b36 d896bf5f 0c7af423 | section 1: joins miss, `BareNumbers.floats`, `Meeting.held`, `MetValue` and `GivenArgument` |
| ad130670 bca40128 4823dc42 37a96b93 | section 6: `LackStep`, `PathStep`, `ChangedPart.changed`, `CallInfo.unionTy` |
| 94ba0fd0 c960ac8d d972bf68 | section 4 |
| b24754a8 e0dcf5d3 3eaa15c7 | section 2; one fault refused twice (a defect, with its case); `JoinedPart.ty` |
| 286edc7e | the rest of section 1 |
| 484dd0ce afadedc1 e2f7e9e9 | section 8: guards against type 0, tests that name `failedType`, missed `ast.declType` reads |
| e410a5ce | section 5: the types of an owner and of a shadowing name miss |
| 351d6a5f | section 3: `fieldPathType` misses |
| 873ba2b0 | a defect: `maxon fix` cast only some arms of a returned match, with its case |

`--completes=` of the last landing takes every one of them.

## On this branch, not landed

Nothing: every written slice is on main. The branch is main's tip with this file.

## Chosen on the way

- `FixedArg` (open, or fixed at a type) is for lists parallel to the type parameters; a list parallel to the value parameters
  holds `Want`. Refused: one shared some-or-none union, and a converter back to type 0.
- The plan's rows `Undecided.bound`, `ClosedColumn.at`, `MetValue.own/form/given`, `CaughtFailure.error`, `PendingDefault.owner`,
  `PendingKept.library`, `KeepCall.library` and `PendingMember.ty` never hold type 0 (by reading every writer): nothing to do.

## Left, in order; traced, not written

A. `callErrorType`, `recordedErrorType` (check/calls), `fnErrorType` (check/ranges): all three throw `ast.Miss`, with a bool predicate
   for the three sites that ask only whether anything is thrown. Readers: calls:98, async:33 and 133, deeds:376, fixes `ownFailure`,
   ownership_expr:2071, 2173, 2218, ownership_borrows `errorTypeOwn` (:43, :813, :885), stmts `ownProtocolCall`, ranges:1902,
   ranges_expr:756, 1884, 2103. At ranges_expr:2103 the miss may just return: `rangeRequirePropagates` has refused already.
   That `ast.mayBorrowAsParam` and `carriesFunction` of type 0 are false was NOT read: check it first.
B. `ProtocolCall.thrown` (check/stmts): readers stmts:960, 1147, expr:258. A two-case union (nothing, or raises a type).
   `RequirementAt.thrown` and `FuncEntry.errTy` stay: ir reads them.
C. `errorOf` (check/declare): callers declare:912, functions:315. Misses only for a requirement's clause that names no error; write
   `errTy` only where there is one. Its local `t = ast.noType` (a tuple, or unresolved) means `failedType`.
D. `ProtocolCall.result`: a union in place of `found`; readers stmts:801, 965, 1010, 1020, 1147, expr:258. `IterationInfo.cursorTy` can
   stay. `addedProtocolCall` must still call `substituteType`, since that interns.

Line numbers are of wip/1091-c (225bf54c10). Not traced: `RequireSide.ty`, `PendingBound`, `TypeEntry.selfParam`, the rest of section 7.
Held by ir: `rawTypeOf`, `familyOfSelf`, `messageUnionOf`. Eight lines of opens, joins and args wait for `NodeTypes.at`, `ParamSpec.ty`,
`FuncEntry` and `familyOfSelf`.

## The last landing still owes

1. The one review, over all commits above. Its first half, the guards that 484dd0ce took out, is done and clean (at the end of this file).
   The second half, every other commit, was under way when this was written; where no second half stands at the end of this file, make it. What it asks:
   - Section 8 took out some 30 guards against type 0 because the test behind each answers the same for type 0. Is that so for each, and does
     an ABSENT type (not a failed one) still reach any? Then that guard was hiding a place to fix.
   - May a function type with a failed parameter now join where it did not before? Its author could not reach it, and did not prove that
     nothing can.
   - The new panics: a value that is read has a type; a part whose place has joined wants one; the owner of the message union of an
     instance has a type (check/context). They rest on reading and on the cases that ran.
   - Does any program reach the new miss in the two readers of `fieldPathType` (check/ownership_expr, ownership_stmts)?
2. The cost: the two commits to compare are 4291e7f3 (main before 8e48af38) and the task's last commit.
3. `gate land --completes=...`: the waits ledger and the other steps that `--earlier` leaves out have not run.

## Checks made

`maxon test maxon-bin/check` passed (45) on each agent's final tip, and the error cases of the codes that the changed functions raise
(up to 990 in one run). Before sections 1 and 2 and after them the compiler builds `maxon-bin` to the same bytes. No fuzz. The orchestrator measures the cost.

## Traced and left in sections 6, 7 and 8

Section 6
- `CaughtFailure.error`, `PendingDefault.owner`, `PendingKept.library`, `KeepCall.library`, `PendingMember.ty`: hold no `noType`. Every writer gives a real type (guarded, a declared record, a `keep` method's owner, `allocShell`). Nothing to remove.

Section 7 (I took only `noteMemberUse`, `call:`, `converts`; the rest of the section I did not trace)
- `queuePlace`: its `t != ast.noType` stays. `queueArguments` passes type-argument list entries, which may be "not fixed yet"; and its `holder` default is section 7's own.

Section 8, left
- The node may never have been typed (waits on section 10 item 1): `calls.leavesReceiverUntyped`, `calls.writtenCallee`, `replacing.noteGiven`, `startedheld.walkHeld`, `ownership_expr.readsScalar`.
- Absent and failed both arrive, or a non-dead guard whose callers may pass absent: `brands.seenInstance` (an error type of a function that throws nothing), `brands.isSelfResult` (`ownerTy` none, `retTy` failed; both 0 answers true), `brands.bringArgument` (`ParamSpec.ty`), `calls.refusedHook` (the cursor can be a `ProtocolCall.result` that found nothing), `preconditions.originUnlessParam` (`ownerTy`), `from.literalAdvice` (`wanted`), `declare.errorOf` (a tuple and an unresolved name).
- A list of `ast.Widening` whose 0 entry I did not trace to its writer in `ast`: `targetreach.addWitnessBoxes` (`made.held`), `interfaces.requireHoldable` (`from`).
- Local "none found yet" accumulators, no failed check: `context.boundByName` (`found`), `brands.extendedThrough` (`next`), `stmts.mergedAwaitError` (`sendTy`, `reply`).
- Constructors that read a slot which still holds it (section 9): `Want.ofType`, `WithinType.ofOwner`, `SeenType.holding`, `written.ofType`.
- `args.addParts` `declared` (the join family's).
- Reads of held sources (`extendedIface`, `ownerTy`, `errTy`, `paramOwner`, `familyOfSelf`, `messageUnionOf`, `rawTypeOf`, `boxedTo`, `callErrorType` and kin) are not failed tests.

## Type-0 guards removed in 484dd0ce where an absent type may still arrive

Each removal is behaviour-identical: the entry of type 0 answers the guarded test as the guard did (read predicate by predicate). The list matters for the end of the work: when absence becomes a union, these callers have to hand over something else. "May" means I did not trace every caller for absence.

- Asked of any type, so an absent one may arrive: `typeHasKind`, `isConstInt`, `isConstFloat`, `isFloatRange`, `typeIsNamedFloat`, `typeIsAnonFloat`, `typeIsAnonInt`, `typeIsNamedInt`, `typeIsNominal`, `copiesView`, `isPartedType`, `followsTable`, `holdsTable`, `holdsNull`, `refusesHeldVector`, `numberPrecision`, `takesSingle` (its `failedType` test stays), `namesParam`, `dropsNothing`.
- A known absent source: `viewOfArray` (`owner`: a free function), `placePolicy` (`nt`: a function of no type), `localHasMember` (`shadowingType` found nothing; it still returns `noType`, section 5), `unclaimedIn` (`thrown`: throws nothing), `messagesAt` (`u`: no message union), `brandOfType` (an error type of none), `markSignature` and `mentionedPlaces` (the same), `requireConformance` (`arg`: an unfixed type argument), `checkViewComparesArgs` and `checkElementsComparable` (`callElement` of none), `followGrowth`, `hiddenDeclIn`, `declaresInstanceMember`, `noteDroppedTemporary`.
- A node that may never have been typed: `viewCopyOf`, `literalItemBrand`, `isViewValue`, `judgeMatched`, `failVoidSend`, `voidCalleeText`.
- The guards in `args`, `expr.refusesFallbackKind` and `services` that my commit first removed are not in it: the rebase took main's form.

`localHasMember` in the list above is done since: e410a5ce.

## The review, first half: the guards that 484dd0ce took out

No defect. Base and final compiler gave the same exit code and text for about 17000 spec programs, some 12000 of them with one name broken.

### Review of half1.diff (484dd0ce)

Defects: none found.

#### What type 0 answers (read)
ast/types.maxon TypeTable.new pushes the entry at handle 0 into sharedSlot: kind `invalid`, no args, params, decl, fields; originOf(0)=0.
- typeKind(0)=invalid (ordinal 0 of the handle's kind bits); typeEntry(0) is a pure read; no noteX, `reads` or dependency is filed by either.
- isNumber/isFloat/isFloatRange/hasParts of invalid: false. forks(0): false; mentionsTypeParam(0): false; mentionsType(0,a): only a==0.
- statesCount, comparesInPlace, isGrowOnlyTable, isPlainRecord, isBrandable, isTupleType, typeIsNominal, hasExtensionKey (ineligible), isConstantResult: false.
- lacksWithin(0) returns ok before the search cache; lendsPlace(0): false; enumNumber(0): none before rawsNumber.

#### Judged right (read): every guard of the diff
Guards that gave `true` or left early first: checkElementsComparable, messagesAt, brandOfType, literalItemBrand, numberPrecision, placePolicy,
takesSingle, markSignature, mentionedPlaces, holdsNull, refusesHeldVector, noteDroppedTemporary (unsettledMember is a pure read), holdFallback
(lendingCall is a pure read, returns before lentTries.insert), requireConformance (still ends in failBound), failVoidSend, hiddenDeclIn.
followsTable now puts key 0 -> false in known.tables: harmless (IntMap takes key 0, nothing walks the map).

#### Ran
- p1/fuzz.py: 12060 spec programs with a type or a value name broken, `check` by base and land: same exit code and text in all (11872 refused).
- p1/plain.py: 5000 spec programs unbroken: same in all.
- p1/absent/main.maxon: clause on a free function, failed fields, constants, tries, matches: same text.
No compiler panic seen. Compared `check` only, not builds, caches or digests.

#### Callers that hand over an ABSENT type (read)
- check/functions.maxon:339 -> placePolicy `nt`: the function has no owner type (misplaced clause, E3946).
- check/reads.maxon:123 -> markSignature `entry.errTy`: the function throws nothing.
- check/interfaces.maxon unclaimedIn: `at.thrown`, the requirement throws nothing (`named` holds it as an element).
- check/deeds.maxon:377 -> namesParam `info.receiverTy`: a call with no receiver (calls.maxon:708, 1594, 1794, 2124 and others).
- check/deeds.maxon:220, 236, 252, 337 and judgeMatched: nodeType of a node that may carry no type (suspected, not shown by a run).
Not absent but failed: field.ty, param.ty, retTy (FuncEntry.make starts it at failedType), local.ty, noteConstantType's owner (calls.maxon callSibling uses failedType).

#### Nit
check/floats.maxon takesSingle keeps `t == ast.failedType`, which the tests after it answer alike too; not wrong.

#### Not covered
Output of builds, cache and digest bytes, other targets, multi-file programs in the fuzz; not every caller of typeHasKind (too many) was traced for absent types.

## The review, second half: every other commit

No defect of this change shown. Parts were not read: see its list.

### Review of half2.diff

#### Defects of this change, shown by a run
None.

#### Crashes that base has too (not from this change; found by mutation, ran)
Each source is beside its `.diff` in `p2/m1/`. Both compilers panic alike.
- `004326.maxon`: panic `TypeEntry.typeArgs: an index past the end` (types.maxon:1292).
- `008656.maxon`: panic `TypeEntry.typeParams: an index past the end` (types.maxon:1296).
- `010350.maxon`: panic `ast: <invalid> is no scalar with a layout of its own` (storage.maxon:937, base 936).

#### Suspected, not shown
- `check/joins.maxon:joinCalls`, `joinArgs`, `joinPosition`: base took a joined part of type 0 for "does not join"; now two
  function types or instances that both have a failed type at one position can join with it. 720 programs (`p2/a3.py`: a failed
  parameter `Nope`, `Array with Nope`, a tuple, a function type, beside six pairs of a second parameter, in ten joins, as named
  functions, closures and parameters) gave the same output in both. In none of them did either compiler report a clash, so the
  difference seems hidden behind the first error. If it is to be as base: throw the miss where the joined type is `failedType`.
- `opens.maxon:takeForms`: no longer interns the type beside a written argument that has no type. Only the numbering could differ.

#### Intended changes, seen
- Two constant arrays that no one type holds: one error and not two, for `==` and for `.equals` (`p2/m1/006703.diff`).
  In the `.equals` case the dropped error is "Value 18446744073709551615 is outside the range", the kept one "no common integer type".
- `maxon fix` of a returned match (`p2/f1`, `f2`, `f3`): right for an arm no path reaches, a conditional, a parenthesised value, a
  `try` arm, an arm that is a cast to another type, a named type, arithmetic, `panic`, a literal, a nested match. Base left these
  refused (E3005). What still fails after the fix was refused before it with an error that has no fix (arms of mixed aliases).
  A parenthesised conditional comes out as `((n if m > 3 else n)) as Small`: it compiles, with a needless pair of parentheses.

#### Run
- `p2/fuzz.py plain`: 12800 of 23320 unmutated programs of specs/ and tests/ (time limit, in alphabetical order, so later specs and
  most of tests/ did not run): same output and exit code in all.
- `p2/fuzz.py mut 11`: 12400 mutated programs (unknown names and types, mixed literals), 11998 with an error: 4 reported, the three
  crashes above and the intended change. How many stopped at a syntax error was not counted.

#### Judged right by reading
- args: FixedArg, fixArg, unifyBounds, infer, inferRest, restingArg. partsGiven gives no part of type 0 (addParts returns).
- opens: BareNumbers.joined, joinNumbers, coveringPart, filledForm and erasedForm, the memo of joins, HeldBeside.
- joined: joinedType, giveBranch, readBranch, joinedUnboxed. Want.known takes a failed type as nothing said, as Want.ofType(0) did.
- joinedConstants: both callers stop after failedType. ownership: fieldPathType and its three readers.
- Panics of joinedBesideWaiting, joinedForms, joinParts, clashingPair, metValues, joinBeside, openDefault, JoinedPart.ownType,
  readWaiting, readsAgain: no path found by reading, and none hit by the runs.

#### Not covered
- The panics in check/context (owner of a message union), lacking, paths, tables (CallInfo.unionTy) and enumlookup: seen, their
  callers not traced; only the runs speak for them.
- Not read: the commits of changes, loops, extensions, closures self field, rawvalues, literals (in part), aliases and brands.
- Question 4 (misnamed failedType, unions of more than two cases): only for what is listed as read; nothing found there.
- A float arm of a returned match: my program for it was refused for another reason.

## After the review

- The suspicion of the second half about joins of failed parts is mended: two guards in check/joins (`joinShapes`, `joinPosition`), local commit ac233b41e7, being landed with `--completes=` over every commit of the table. 720 programs with a failed part: the same output as base.
- The three older crashes are maxon#1270, not of this task.
- Left: that landing, if main does not have "Types with a part whose check failed join at nothing"; the files that the second half did not read; then slices A to D.

```diff
diff --git a/maxon-bin/check/joins.maxon b/maxon-bin/check/joins.maxon
index e6ff1b5fa8..7a136b36fd 100644
--- a/maxon-bin/check/joins.maxon
+++ b/maxon-bin/check/joins.maxon
@@ -84,2 +84,4 @@ function joinShapes(p ast.Project, mutates ms ast.ModuleState, parts ast.TypeIDL
 	let first = table.itemAt(given, at: 0)
+	// A failed part was reported where it failed, and joins with none, itself included.
+	if first == ast.failedType then throw ast.Miss.notFound
 	if given.count() == 1 then return first
@@ -160,2 +162,3 @@ function joinPosition(p ast.Project, mutates ms ast.ModuleState, types ast.TypeI
 	end 'same'
+	if isSame and first == ast.failedType then throw ast.Miss.notFound
 	if isSame then return first
```
