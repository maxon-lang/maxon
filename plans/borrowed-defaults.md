# A borrowed result and an omitted default: ruling and plan

Not approved yet: the maintainer decides. This file is for the branch alone and does not go to main.

The commit below this one closes the use after free, and must not land as it is: it also refuses sound programs, such as
`return s.trim()` in a function that returns a borrowed String (E3926), and it breaks
tests/run/a-string-literal-is-borrowed-for-the-whole-run.maxon and tools/gen/rule/fits.maxon. Its release note says that every
newly refused program read freed memory, which is false for those. The two small defects that the plan lists (a header that
spans lines, a cycle of defaults) are being fixed apart from it. The first two commits of the branch are #837's parts:
rebase onto main without them once #837 is there.

**Decision:** option 1, narrowed. A callee's body decides which parameters its *returned place* may lie in, and nothing else. It lands in one commit with `caff1f0fdd`, as an issue of its own, after #835 and #837. **It needs the maintainer's approval (`needs-approval`):** it changes a written language rule (docs/SUBSET.md, "Its call is a projection"). Nothing goes on `main` against the use after free meanwhile.

**The fact that decides it:** Maxon already does this for some methods.
- `lenders` (check/paths.maxon:361) returns the receiver alone where `ast.lendsByAddress` holds. For a `let`-receiver method, `check.lendsInSelf` proves that from the body (check/bodies.maxon:337), and it is published in `CallFacts.lendsPlace`.
- I ran it. For a record method `mine(other Nums = numbers(5)) returns borrowed Nums` whose body returns only `items`, both `return b.mine(numbers(7))` and `return b.mine()` compile and run, on the base and on `caff1f0fdd`.
- `trim` misses out only because `mayLendInSelf` leaves out every String result (bodies.maxon:308-318). Its real question is "may this come back as an address?", which is a different question.

**Structural cause:** one fact answers two questions, "how does the place come back" and "what does it lie in". The second then has no answer for a String, a tuple, a free function or a static.

---

## RULING (public text)

**New `design` issue:** "A call's borrowed result lies only in the parameters its function returns a place of; an omitted default lends as a written argument does". Labels `bug`, `compiler`, `design`, `needs-approval`; P1.

**Decided**

1. **What a borrowed result lies in.** The result of a call of a function that `returns borrowed T` lies only in the parameters, `self` among them, that some `return` of that function may give a place of. The compiler proves this from the body and publishes it with the function's other facts. It is one fact, and every rule that asks what a call's place lies in reads it.
2. **Where the body does not decide.** Every `let` and `mutates` parameter that can hold the place lends, as today, for:
   - a call through an interface's requirement, an interface value or a type parameter's bound;
   - a call of a function value;
   - a built-in, whose table says what it lends;
   - a return whose place the proof cannot follow.
3. **Omitted equals written.** An argument that is left out lends exactly what its default would lend if written there. The two forms get the same verdict, with one exception: a default whose place lies in the executable's data is accepted. A record literal's omitted field follows the same rule.
4. **What stays judged by the signature:**
   - a result that is itself a value holding a borrow (a cursor, a view in a record);
   - an error;
   - what a call may store in a `mutates` argument;
   - what an `async` call's coroutine holds.

**Reason**
- The default is freed at the end of the statement, so `let x = pick()` reads freed memory when `pick` returns its default.
- Counting every default as a lender closes that, but it also refuses `return s.trim()`, where no path returns the set. The author cannot see or change the omitted argument, so such an error names nothing wrong in the program.
- The body already decides this for a method that lends a field of `self`. The rule now holds for every function instead of one kind of method.

**Refused today, compiled by 0.6.0**

| Program | Code | Why |
|---|---|---|
| The result is bound, stored or passed on, and the callee may return the default | E3927 | reads freed memory |
| The same, returned from a `returns borrowed` function | E3926 | reads freed memory |
| A walk, an error a handler names, a field or a coroutine that borrows the default and outlives the statement | E3927 | reads freed memory |
| A `mutates` call that could store a borrow of the default in a place whose type holds one, though its body does not | E3927 | the types allow the store; the written argument is already refused |
| `finish(async f())`, where the coroutine borrows a default and `finish` awaits it | E3927 | the promise leaves the statement's sight; the written argument is already refused |

The last two rows are sound programs. The release note says so.

**Accepted now, refused before:** the written form where the callee never returns that parameter (`return s.trim(CharacterSet.whitespacesAndNewlines)`), and changing such an argument while the result is still used. `trim`, `trimStart` and `trimEnd` need no `.clone()`.

**Ruled out**
- **Judging by the signature alone, with `.clone()` as the fix.** It refuses sound programs and adds copies.
- **Changing only the library's `trim`.** Every user function of that shape stays refused.
- **Inferring stores, errors and borrow-holding results too.** That is a general flow analysis of what points to what, which the old compiler's memory model failed on. This fact looks only at returned places.
- **A type test (a String cannot lie in a type that holds none).** It fails as soon as the type gains a String field, and says nothing for generics and interfaces.
- **A word in the signature, as Rust's lifetimes.** It is new syntax, and every unmarked function keeps the loss.
- **"A method lends only from `self`", as Rust's elision.** It refuses sound methods and leaves free functions unsolved.
- **Making the static set last the whole run.** A `Set` is built by code where it is read, so it cannot be laid out in the data, and this would mend one default only.
- **Keeping the default alive for the caller's whole function.** It cannot serve a `return`, and it holds hidden memory in loops.

**Existing rules**
- **Amends** docs/SUBSET.md, "the result borrows every argument the call passes to a `let` or `mutates` parameter".
- **Extends** the decision on #584 that a method's body alone decides whether it lends by address.
- **Qualifies** docs/regions.md, "Every check reads one function and the signatures it calls": published facts of the callee count as part of what is read.
- **Consequence:** a body edit that starts returning another parameter can break callers. For the library, that owes a release note.

**Prior art**
- **Go:** escape analysis infers "leaking param to result" from the body, exports it per parameter, and assumes the worst for a dynamic call or a missing body (`escape/leaks.go`, `escape.go:425-480`, `call.go:390`). Maxon adopts all three. It departs in using the fact for a verdict, not only for allocation.
- **Hylo:** the source of the current rule, that a projection borrows all its `let` arguments.
- **Rust and Swift:** they put the answer in the signature. Maxon departs because it already infers such facts, and an unmarked signature would still refuse `trim`-shaped functions.
- **Old compiler:** its `trim` returned an owned `String`, so the question never arose.

**This accepts programs the approved rule refuses, so it is an amendment.** The evidence owed is listed in the plan.

**Wiki:** I found no `Design-*` page that covers this. The new issue is the record. `Design-verona-regions` is superseded and does not change.

---

## PLAN: one task, one commit, `/land`

**Goal:** close the use after free, and refuse no program because of a parameter its callee never returns.
**Depends on:** approval; #835 and #837 landed; no other work under way in the files named below.
**Base:** `caff1f0fdd`, rebased. The two halves must not land apart: `caff1f0fdd` alone refuses `trim`, and its lowering fix alone would turn compiler crashes into programs that read freed memory.

**Area**
- `check/`: paths, bodies, stages, the `ownership_*` files
- `ast/tables.maxon`, `driver/cache.tsv` and the generated cache files
- the `ir/` files of `caff1f0fdd`
- one door in `fuzz/ownership.*`
- docs, release notes, tests

**Kept from `caff1f0fdd`:** all of it (`passedLenders`, `DefaultLends`, `keptDefault`, `enterValue`, omitted record fields, its four cases). Two things change: the release note, and `lenders`, which now filters by the new fact.

**Design to follow**
1. **The fact.** `CallFacts` gains, for each function that `returns borrowed`, the list of parameter positions its place may lie in. `FuncParamsMap` already has that shape.
   - No entry means every parameter.
   - An empty entry means it lends from none (it returns only literals or data).
   - An instance asks its generic (`funcOrigin`).
2. **The walk.** Each `return` is followed as `placeBases` follows a place:
   - fields, elements and views;
   - both values of a lent `try`;
   - the operands of a function value's cast or conditional;
   - each element of a lent tuple.
   
   A nested call contributes its own lenders filtered by its own fact, omitted defaults included. A `let` is followed to its initialiser. Anything else (a `var`, a `for` variable, a payload binding) means every parameter. There is no second copy of `placeBases`.
3. **The fixed point.** Start empty and grow until nothing is added, over the module's functions, beside `decideLenders` (check/stages.maxon:322). That is before the ownership pass and after the verify of the modules named. Declaration order must not matter.
4. **One reader.** `lenders` keeps its receiver-alone branch for `lendsToChange`. Its `lendsByAddress` half goes, since the new fact covers it. `lendsByAddress` stays for how a place comes back. `callLenders` does not read the fact.
5. **Bodies with errors.** A function with a refused body causes no follow-on refusal at its callers, as `assumeLender` arranges today.
6. **The message.** Where a default is the reason, it names the parameter and says the function may return a place in it.
7. **Release note.** Replace "0.6.0 compiled these programs and read freed memory" with a text that is true of the two sound rows. Its `Fix:` is to bind the value to a variable and pass it.
8. **Defects found on the way, fixed here:**
   - A function header that spans lines panics `--verify-ir`.
   - Two defaults that omit each other overflow the compiler's stack. That must be a compile error at the declaration, as a cycle of constants is; reuse that code if it fits.

**Tests**
- **Must pass unedited:** `tests/run/a-string-literal-is-borrowed-for-the-whole-run.maxon` and `tools/gen/rule/fits.maxon`.
- **Run:**
  - `param.maxon`, `loop.maxon` and `g-w.maxon` (below);
  - a free function and a static that return their first parameter;
  - a two-step chain, a recursive pair and a generic instance;
  - a callee in another module;
  - a written argument changed while the result is used.
- **Errors:**
  - a callee that returns the default on one path only (I ran this shape: `caff1f0fdd` gives E3926, the base accepts it);
  - the same through a `let`, a `var`, a lent `try`, a tuple and a chain;
  - the same function called directly (accepted) and through a bound, an interface value and a function value (refused);
  - the two sound rows above.
- **Cache:** an edit of a callee's body that starts returning the other parameter must recheck its caller in another module.

**Evidence for the amendment (only this)**
- One fuzz door, "a call whose callee returns some of its parameters", omitted and written, at 2,000 programs per oracle (`interp`, native `--sanitize`).
- A mutation gate: drop a parameter from the fact; treat "no entry" as "none"; skip the fallback of a lent `try`; read the implementation's fact at a bound call. Each must be caught.
- A verdict diff over every program of the repository (26,415 when it was last made). The only new refusals allowed are the table's rows.
- A red team on the walk alone.

**Areas to sequence:** `fuzz/` and `check/ownership_async.maxon` have other work under way. After it lands, `lendDefaults` moves into `asyncExprOwn` and its dupes row goes.

---

**Question for the maintainer:** may the body of a function that `returns borrowed` decide which arguments its result borrows, so that `s.trim()` stays legal once defaults are followed? I recommend yes. The alternative is `.clone()` at such calls.

**Row for the inspirations table:** what a call's result lies in. Go's escape-analysis parameter tags (`cmd/compile/internal/escape`); Hylo's projections; Rust's lifetime elision.

## What this rests on

**Run** (the compiler before and after the commit below this file, under `interp`):
- the record method above;
- a method that returns its default on one path;
- a free function that returns its first parameter (`caff1f0fdd` refuses it, the base accepts it);
- the written `trim`, and `keeps-none`.

**Read in the code:** `lenders`, `placeBases`, `lendsInSelf`, `decideLenders`, the order of `moduleVerify`, `CallFacts`, `passedLenders`, `requireAbsorbedBy`, `ownership_defaults.maxon`, `constform.maxon` (a `Set` written with `from` is built where it is read), and Go's escape files.

**Assumed, not checked:**
- What 0.6.0 does. Runs of the released compiler by the author of the commit say so.
- The matrix of positions, the count of programs, and the two extra defects.
- That a call through a bound or an interface value finds no published fact. My probe of it did not compile, so its test is required.
- How Hylo, Rust and Swift behave. That is from the repository's text and general knowledge, not from their sources.
- That a cycle of constants has an error code that fits.

## Programs

### param.maxon: sound; must compile

```maxon
function tidy(s String) returns borrowed String
	return s.trim()
end 'tidy'

function main() returns ExitCode
	let s = "  a b  "
	print("{tidy(s)}\n")
	return 0
end 'main'
```

### loop.maxon: sound; must compile

```maxon
function main() returns ExitCode
	let s = "((a b))"
	var t = s.trim()
	while t.startsWith("(") 'p'
		t = t.sliceBytes(1, endPos: t.byteLength() - 1).trim()
	end 'p'
	print("{t}\n")
	return 0
end 'main'
```

### g-w.maxon: sound, the argument written; must compile

```maxon
function greeting() returns borrowed String
	return "  hello  ".trim(CharacterSet.whitespacesAndNewlines)
end 'greeting'

function main() returns ExitCode
	print("{greeting()}\n")
	return 0
end 'main'
```

### keeps-none.maxon: sound; refused with E3927 by the ruling

```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

function numbers(n Num) returns Nums
	return [n, 8, 9, 10]
end 'numbers'

function walkOf(from Nums) returns Walk
	return try from.createIterator() otherwise panic("empty")
end 'walkOf'

type Rope
	export var walk as Walk

	static function of(consumes w Walk) returns Self
		return Self{walk: w}
	end 'of'

	function add(mutates self, extra Nums = numbers(5)) returns Num
		return try extra.get(0) otherwise 77
	end 'add'
end 'Rope'

function main() returns ExitCode
	let xs = numbers(3)
	var r = Rope.of(walkOf(xs))
	let n = r.add()
	let noise = numbers(99)
	let text = "noise {noise.count()}"
	print("{n} {r.walk.current()} {text}\n")
	return 0
end 'main'
```

### stores.maxon: reads freed memory; must be refused with E3927

```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

function numbers(n Num) returns Nums
	return [n, 8, 9, 10]
end 'numbers'

function walkOf(from Nums) returns Walk
	return try from.createIterator() otherwise panic("empty")
end 'walkOf'

type Rope
	export var walk as Walk

	static function of(consumes w Walk) returns Self
		return Self{walk: w}
	end 'of'

	function add(mutates self, extra Nums = numbers(5)) returns Num
		self.walk = walkOf(extra)
		return try extra.get(0) otherwise 77
	end 'add'
end 'Rope'

function main() returns ExitCode
	let xs = numbers(3)
	var r = Rope.of(walkOf(xs))
	let n = r.add()
	let noise = numbers(99)
	let text = "noise {noise.count()}"
	print("{n} {r.walk.current()} {text}\n")
	return 0
end 'main'
```

### async-consumed.maxon: sound; refused with E3927 by the ruling

```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

function numbers(n Num) returns Nums
	return [n, 8, 9, 10]
end 'numbers'

function walk(from Nums) returns Walk
	return try from.createIterator() otherwise panic("empty")
end 'walk'

function readWalk(at Walk = walk(numbers(5))) returns Num
	return at.current()
end 'readWalk'

function finish(consumes q Promise with Num) returns Num
	return await q
end 'finish'

function main() returns ExitCode
	print("{finish(async readWalk())}\n")
	return 0
end 'main'
```
