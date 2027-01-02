# The language subset the compiler implements

What the compiler of `maxon-bin/` accepts and how each part works, by feature. It is the source the language reference
is rewritten from; where a rule differs from the old compiler, `DIFFERENCES.md` says so.

## The subset

- `function` (a body may have no statement; every other block with none is `E3082`), `type` (fields, defaults, methods, `static function`, `static let`; a function parameter may have a default, see "Default parameter values, static fields, default throws and fallthrough"), `enum` (integer, float, string, record and function raw values, see
  "Raw values"; methods, `static function`, `static let`), `union` (payloads, methods, explicit tags, `static function`,
  `static let`), `interface`, `typealias X = int(a to|upto b)`,
  `typealias X = bits(n)` (see "Bit patterns"), `typealias X = float(a to b)` (see "Floats"), either range with `implements Parent` (see "Integers"), `typealias X = Box with Count` (also in the body of a type, an interface or an extension), a top-level
  `let` constant. A function, a type, a union and a foreign type can be generic (see "Generics"). A `type` or a `union` can say
  `is noncopyable` right after its name (`type Socket is noncopyable`; never an `enum`), which takes `Copyable` from it,
  and a method of either can be a destructor (`function commit(destructs self)`), which takes both (see "Capabilities and
  destructors"). A `service` is a `type` written with `service` in place of `type`
  (see "Services"). A `foreign type`, on x64-windows, x64-linux, arm64-linux and arm64-macos, is a C library that a worker process
  runs: its `foreign function`s have no body, one with `has symbol "<name>"` calls the C function of that name, the compiler supplies its `open`, `close`, `lastError`, `keep`, `release`, `serve`, `missingFunctions`, `setDeadline`, `ender`, `workerId`, `allocate`, `freeBlock`, `writeBlock`, `readBlock` and `readMemory`, and
  every call of C waits (LANGUAGE_REFERENCE.md, "Foreign Libraries"). A C function may take a function that C calls, whose first
  parameter is the library value, for one call or kept until `release`. C may call it on a thread that it made too, which a
  `serve` answers while no call of C goes on. A `ForeignBlock` of `allocate` is memory of the worker that C may keep, ended by `freeBlock` alone. A `foreign pointer Name`, one line at the top level, is an address that C alone makes: it is moved and
  never copied, a C function that `consumes` it or its `abandon()` ends it, and one left over is refused (`E3919`). Its
  `taking(address)`, called in the body of a foreign type alone (`E3188`), makes one of an address that C set. What C gives or takes as null
  is the library's `ForeignMaybeNull`, which stands at that border alone (`E3931`). `Rec.layoutInC` is C's layout of a
  record `Rec` that crosses to C, a `ForeignLayout`.
  A name is declared once per type, interface or module, whatever its parameters (`E3006`), as in maxon; only requirements
  of one name in an interface and one it extends are told apart by a call's argument count.
- Function values (see "Function values"): a function type, named by a typealias
  (`typealias Step = function(Count, mutates Box) returns Count`, also in the body of a type, an interface or an extension, and `... mutates captures` for
  one whose closures change what they capture), a function named without a call, a closure `function(n Count) gives n +
  offset` (its parameters' types and its result may be left to the function type it is written for), a call through a
  value (`f(x)`, `self.op(x)`, a module-level `let`), and a cast to another function type (`h as Callback`).
- A cast to a type that is not a number is the value itself, which takes the operand as `let` does (a cast between two brands of one place reads it): to the type the value
  has (a literal is written as the target, `[1, 2] as Ages`), or between two instances of one generic whose type
  arguments are one type or integer aliases of one name, range and domain (the library's `Byte` and the author's), neither of
  which implements `TableKey` (a key is one declaration), as maxon retags a container. A cast to another instance is `E3131`, and to any other type that is not the value's `E3009`.
  A cast between two tuple types is the exception: it converts each element as `element as T` would (see "Tuples"). No cast copies.
- `extension` blocks (see "Extensions"): methods, static functions, static lets and conformances added to a type, an enum, a
  union, `Array`, `Map`, `String`, `bool`, `int`, `float` or a built-in record from outside its body.
- `let`, `var` (with a value, or `var x as T` without one), assignment to a variable, a field or an element,
  `_ = call()` (a discard of a value that already exists is `E3067`), `if`/`else if`/`else`, the single-line if (`if count == 0 then return`, see below), `if let x = try call()` and `if try call()` with an `else` (the `try` of an expression that can fail), `while`, `for i in a to|upto b`, `for x in xs` over an array (and `for mutates x in xs`, which lends an array's elements to change: see "Where it differs from Maxon" in DIFFERENCES.md), a `List`, the grapheme clusters of a `String`, a range value, or any value
  whose type has maxon's iteration protocol (a type of the program, a type parameter through its bounds, an interface
  value through what its interface requires), `for (i, x) in xs.enumerated()` over any of these with the index of each element, `for (k, v) in m` over the library's `Map`, whose iterator lends each entry, and `for c in E.allCases` (see "Primitives"), `parallel` over a range, an `Array` or its `enumerated()` (see "The parallel loop"), `match` as a statement or expression
  (case, literal, range, float and string patterns, a range open at one end as maxon's `min to x`, `min upto x` and `x to max`, whose open end is the subject type's own bound where the subject is an integer and compares nothing on that side where it is a float or a Character, `or` alternatives, `default`, `panic` arms, `default throws E`, and `stmt and fallthrough`), `break`/`continue`
  with labels, `return`, `await p` of a promise of a
  function that returns nothing, and a `try` block with or without a handler (see "Checked arithmetic").
- `async f(args)` and `await p`, `Promise with T` and `Promise with (T, E)`, `sleep(ms)` and `Scheduler.yield()` (see
  "Coroutines: async and await").
- A statement after a `return`, a `throw`, a `break`, a `continue`, a `panic(...)` or a call of a built-in that never
  returns (`Process.exit`) in its block is `E3071`, once for each such statement, at the statement that follows it; a call
  of a function that never returns does not count. What can never run after such a call, or after a block that always
  leaves, is accepted by `build`, `check` and `test`, and `lint` reports it as `E3229` ("Return" in
  LANGUAGE_REFERENCE.md).
  Code after an `if`/`else` or `match` whose every branch returns or panics is allowed and type-checked, but never compiled
  (`ast.Live`): its calls make no instance of a generic. A `break` or `continue` inside a branch does not end the code after
  the `if` or `match`, since a `break` can leave a `match`. No statement that no path reaches in this way, after a call of
  a function that never returns included, is judged by the range analysis: an access there needs no `try`, and a `try`
  block whose only operations that can fail stand there covers nothing (`E3944`).
- A block's label may not be the label of a block that encloses it, or the name of the function, method or type that holds
  it (`E2081`, at the inner label): an `end` names the innermost one, so a repeat leaves it ambiguous. Blocks that do not
  enclose one another share a label.
- A block's label is a word of letters, digits, `_` and `-` in quotes that starts with no digit (`'check-exit'`); a hyphen
  may stand anywhere in it, as maxon, which reads a label as a character literal, allows.
- A single-line if, `if` cond `then` one statement on one line, is the block if with that statement: one `ast.IfStmt` with
  `isLine` set and no label, end or else, so every phase after the parser reads it as the block form. The statement is a
  call or another expression statement (a single-line `try` form among them), an assignment, a `_ =` discard, `return`,
  `break`, `continue` or `throw`; a declaration (`let`, `var`, a destructuring, a tuple assignment), a statement with a block
  and another single-line if are the parser's `E2010` at the statement, which names what the form takes, and an `else` after
  it is `E2010` at the `else`. The parser tells it from a block if by the `then` on the if's line
  (`atLineIf`). `fmt` keeps the form as written and never converts between the two; it breaks no line by width but a
  declaration with clauses ("Layout"), so a long one, written by hand, stays on its line.
  `maxon rewrite --single-line-if <path>...` writes as a single-line if every block if of the `.maxon` and `.maxtest`
  files and of the Maxon blocks of the `.md` files under the paths that
  has no `else`, whose block is one statement the form takes, laid out on the one line between its header and its `end`,
  with no comment on those three lines, whose label no `break` or `continue` in it names, and whose single-line form is at most 120 columns wide, a tab of the indent taking four
  (`syntax.singleLineIfEdits`, `lineIfWidth`); it leaves every other if as it is, so a second run changes nothing.
  The single-line form is the one to write for such an if, by hand as by the rewrite: the code of `maxon-bin/`, `runtime/` and
  `stdlib/` keeps the block form only where the rewrite would, and the gate holds it to that. `--check` runs the same rule
  (`singleLineIfEditsOfFile` is the one place that decides, for the rewrite and for the check) and writes nothing: it prints
  `block if  <file>:<line>` for each if the rewrite would write and exits 1 when there is one. It is not a part of `fmt
  --check`, since `fmt` keeps either form as written and the corpus under `tests/` is laid out in both. The gate's step
  `single-line ifs` (`tools/gate/suites`, in the focused gate too, over the changed files) runs it over `self runtime stdlib` and fails with
  the command that fixes it, `maxon-bin\.maxon\maxon.exe rewrite --single-line-if maxon-bin runtime stdlib`; the converted files of
  `stdlib/` are checked like the rest, since the converter writes their ifs by the same rule.
  The converter writes a converted source file's ifs by running this rewrite over the text
  `fmt` laid out, and every generator writes the Maxon it generates by the same rule (`writeLineIfs`, `tools/gen/output`), so the rewrite finds nothing to do in a generated file; a
  converted spec test's program keeps maxon's block ifs, since the places its test compares are on maxon's lines.
- A `default` arm is the last arm of its match (`E2029`, at the first arm after it), the action of an arm is one statement, so
  a block-form `try` or a `try` with a block handler there is `E2049` as an `if` is, and the operand of a cast is no cast, with
  or without parentheses (`E2079`, at the outer `as`).
- Tuples (see "Tuples"): the type `(A, B)`, the value `(a, b)`, `t.0`, `typealias Span = (A, B)`, a tuple as a parameter, a result or a
  field, `let (a, b) = t`, `(a, let b) = t` and `for (a, b) in xs`.
- Integer, float, bool, string and byte string literals (`b"..."`, a new `ByteArray` of the characters up to U+00FF, one byte each, with `\xNN` for a raw byte; a character above U+00FF is `E1004`), array literals `[a, b]`, map literals `[k: v, k: w]` and `Type from value` over a literal (see "Primitives"), interpolation, arithmetic and bitwise operators, `shl`/`shr`,
  comparisons, `and`/`or`/`xor`/`not`, `x if c else y`, range values `a to b`
  and `a upto b` (see "Iteration"), `as` casts, error enums, `throw`, `throws E`, `try e`,
  `try e otherwise ...` and `try` blocks (see "Errors of the program"), calls with Maxon's
  positional-then-labelled arguments (a label may be a keyword: `File.rename(from, to: dest)`), parameter conventions (`mutates`, `consumes`), `x.clone()`,
  `.name`/`.ordinal`/`.rawValue`, `match consumes x`, payload bindings `case(mutates p)`. There is no subscript: an element is read with `get` and written with
  `set`, as in Maxon, and `a[i]` is a syntax error.
- A keyword may be a name where Maxon takes one as a declared name and nothing else can stand: the name of a function, a
  method or an interface's requirement, a parameter's name (a closure's too), an argument's label and a member after `.`, so
  `function with(...)`, `static function int(...)`, `x.with(n)` and `Log.int(key, value: v)` are code. An operand may be
  one too, which reads a parameter or calls a function so named, `let`, `var`, `if`, `throw`, `return`, `break` and
  `continue` among them, as maxon's parser reads them wherever an operand stands (`return let + let`, `33 + if`): at the
  start of a statement such a word keeps its meaning, as it does where a name follows it (`let n`), and after `otherwise`
  a `return`, `break`, `continue` or `throw` is the statement. A keyword that starts an expression (`true`, `false`,
  `panic`, `match`, `function`, `sizeof`, `countof`, `not`, `async`, `await`, `try`, `parallel`, `_`) keeps that meaning
  at the start of an operand, so a parameter named by one is declared but not read. A bare read of `while`, `for` or
  `end` is refused as maxon refuses it (`E2015`, `reading 'while' as a value here`), and a parameter named `self`, the
  receiver's name, is refused as maxon refuses it (`E2051`). A case of an enum or a union may be named by a keyword, as in Maxon: in the case list a
  keyword followed by the end of its line, a raw value or a payload is a case (`function`, `end`), where one followed by
  a name starts a method, an arm names it before `then`, `gives`, `or`, `panic` or its bindings, and the list and the arms
  are indented, so the `end` of the declaration or the match is never read as one. A variable and a field are not
  named by a keyword, as in Maxon, apart from `from` and `to`, which name a value wherever a name does; a type is named
  by no keyword.
- Built in: `print`, `printError`, `panic` (which takes a string literal or an interpolated string), `freeze`, `share`, `thaw`, `exchange`, the OS functions of maxon's stdlib (see "The OS"), the float functions (see "Floats"), the aliases `ExitCode`, `Count`,
  `ElementIndex` (an index that a `Count` goes where one is taken, and the other way only by `as`), `TableKey` (the parent of a `Table`'s keys, see "Tables"), `FullRangeInt`, `FullRangeFloat`, `FullRangeFloat32`, `Byte`, `ByteArray` (`Array with Byte`), `ByteArrays` (`Array with ByteArray`), `StringArray` (`Array with String`), the limits of the sized integers as constants (`u64.max`, `i32.min`, ...), the `String` methods `byteLength()`, `byteAt(index)`, `sliceBytes(start, endPos: end)` and `toByteArray()` and the static `String.from(bytes)`, and maxon's `isEmpty`, `equals`, `append`, `count`, `contains`, `startsWith`, `endsWith`, `findFirst`, `findLast`, `startIndex`, `endIndex`, `slice`, `sliceLength`, `replace`, `replaceFirst`, `trim`, `trimStart`, `trimEnd`, `toLower` and `toUpper` with the type `StringIndex` (`charIndex()`, `bytePos()`) and the error `StringError`, the enums `ArithmeticError`, `ArrayError`, `MapError` and `IterationError`, the interface `Error`, and the generic types `Array`, `FixedArray`, `Map`, `List`, `SlotMap`, `SlotKey` (see "Primitives"), `Table`, `KeyRange` and `SideTable` (see "Tables") with `sizeof(T)` and `countof(T)`,
  `frozen` (see "Immutable values"). Every built-in is public, so a public signature names
  one. The rest of the stdlib is the library source of `stdlib/` (see "Modules" in COMPILER.md). A lookup that can miss
  throws. A stored absence is a case of a union declared beside its owner.

### Integers

Every typealias is its own type. An integer literal is an untyped constant: it fits any alias whose range
holds it, and constant expressions fold at compile time. A `let` bound to a constant is a constant that each use fits, one
above `i64.max` among them: a literal written above `i64.max` needs a use that admits it, as maxon's does (an argument, a
return, an assignment or an operand beside an alias that holds it, or a cast), and is `E2011` at the literal otherwise,
and a constant folded past it (`let high = 1 shl 63`) is refused only by a use that does not hold it; interpolated, it is
written as maxon writes it, its 64 bits as a signed number in decimal (`-1` for `u64.max`) and as they are in hexadecimal,
octal and binary. A value whose range is known but has no alias,
such as a `for` variable or an intermediate result (below), fits any alias whose range contains it, and goes into
one that does not only through `as`, which checks at compile time for a constant and is otherwise an operation that can
fail. Mixing two different aliases is `E3005`, except at a `return`, which converts an integer to the function's
declared integer type when the range analysis proves that it fits (below). A `var` and a constant name their alias:
`var x = a + b` and `let Total = a + b` are errors until the value is cast, `as <Alias>`.

Between integer constants of no alias, `a shl b` for a nonnegative `b` is the exact product of `a` and 2 raised to `b`.
Like a constant product, it must fit between `i64.min` and `u64.max` (`E3005`). A count of 64 is valid for `0 shl 64`,
while `1 shl 64` loses a bit. To discard high bits, use a bit pattern as the left operand.

**The type of an operation.** `+`, `-`, `*`, `/`, `mod` and unary `-` take their type from where the result goes, and
are computed in a 64-bit word that their operands decide:

- The **word** is unsigned when an operand's type reaches past `i64.max` (a `Count`), and signed otherwise. No word holds
  a type that may be negative together with one past `i64.max`, so the operands are `E3005` and one of them is cast.
- Where the context **expects an integer type** (the target of an assignment, an argument, a return value, a field's
  value or default, an index, a payload, and the branches of a `x if c else y`, a `match` or a `try` that is itself in
  such a place) the result is that type, checked at the operation: `x = x + 1` of a `Score` fails above its maximum. The
  operands need not fit it; only the result must.
- **Anywhere else** (the initialiser of a `let`, an operand of another operator, a comparison, a condition, an
  interpolation, a `for` bound, an argument whose callee is generic, so its parameter's type is not known yet) the
  result is an anonymous range: the exact interval of the operation over the ranges of its operands' types, cut to the
  word. `a + b` of two `Score` values (`int(0 to 1000)`) is `int(0 to 2000)`, so `(a + b) / 2` returned as a `Score`
  needs no check, and `let t = a + b` holds the whole sum. A result past the word is cut to it and the operation can fail
  with `overflow`: `a - b` of two `Count` values is `int(0 to u64.max)` and fails below 0. A `var` and a constant (a
  file-scope `let` or a `static let`) bound to arithmetic are the exception, as in maxon, whose arithmetic keeps its
  operands' alias: they take the nearest alias that the alias of every operand that has one is or implements, where the
  range (of a `var`) or the folded value (of a constant) is inside it, so `let sum = a + a` and `let up = a + 1` over a
  `Small` constant `a` are `Small`s. A constant whose folded value leaves that alias is `E3005` (`Value 120 is outside the
  range of 'Small'`), and one over operands whose aliases meet in none keeps the anonymous range, which a constant may not
  have (`E3005`); a `let` in a body keeps the anonymous range, and `sizeof`, `countof` and a character literal, which are
  bare constants (see "Where it differs from Maxon" in DIFFERENCES.md), give an operand no alias.
- `and`, `or` and `xor` take the alias of an operand that holds the other, and where the alias of a quantity does not
  hold the other operand, which names no alias, `or` and `xor` give the exact interval of the result's bits, as maxon's do
  (`b xor -1` of an `int(0 to 100)` is negative); a shift the type of its left
  operand where that is an alias or a pattern; a shift of a constant of no alias is computed in the word that holds the
  constant, the unsigned one for a constant past `i64.max`, so `high shr n` of `let high = 1 shl 63` fills with zeros and cannot
  fail, where a literal past `i64.max` on the left is `E2011`, as beside any operator: name it (`u64.max`, a `let`) or cast it; a shift of an anonymous range is, as `+` is outside a typed context, the exact
  interval of the shifted values, cut to the word, so `((rounds + 1) shl 2) as Count` of an `int(10 to 14)` needs no check. The
  range analysis bounds a `shr` by its smallest count whatever the type of its left operand, so `(word shr 49) as Top` of a
  `bits(64)` and an `int(0 to 32767)` needs none either. An `and` with a non-negative operand is between 0 and that operand, whatever the other, so it keeps the
  alias of its one named operand wherever that alias holds the interval, though the alias does not hold the other
  operand: `(index + 1) and mask` of two `int(0 to 2^63)` values is of their alias, as maxon's hash table writes it. Of two
  operands of no alias, `and`, `or` and `xor` are the exact interval their bits allow, both in the typing and in the range
  analysis: an `and` with a non-negative operand is from 0 to that operand, and of two that may be negative it is from the
  lower of the powers of two at or below their lows; an `or` is at least the larger operand where neither is negative, at
  least the smaller where one may be, negative where either is, and otherwise no wider than the bits of the larger; an `xor`
  is within the power of two that holds both operands, not negative where their signs agree and negative where they differ.
  So `acc = (acc + 1) and 7` of an `int(0 to 7)` needs no check, and `(a + 0) and (b + 0)` of two `int(-4 to 3)` may be
  `-4`, which an unsigned alias does not hold (`E3057`). `not` keeps its operand's alias where the alias is closed under it (a pattern, or a range that flipping maps
  onto itself, as `int(i64.min to i64.max)` and `Count`), and is otherwise typed as `-` is: by its context, or else the
  exact range of the flipped bits, so `not b` of an `int(0 to 100)` is `int(-101 to -1)`.

An anonymous range goes into an alias only if the alias holds all of it, else it is `E3005` and asks for a cast
(`try t as Score`). A `return` of an integer of another type, an anonymous range included, converts it to the declared
type with no cast, as `value as T` does, where the range analysis proves that it fits, as after
`if count >= 0 and count <= 255` for `return count` in a function that returns an alias of 0 to 255; where it does
not, it is `E3057` ("the value may not fit"), and the fix is `try <value> as T otherwise panic("out of range")`. A
literal that does not fit is `E3005`, and an assignment, an argument and an initialiser still need the cast. Comparisons take any two integers one word holds, an alias against an anonymous range or a constant
included; only two different aliases are `E3005`. An arithmetic operator or a comparison of an integer whose type may
be negative with one whose type may pass i64.max computes in the unsigned word, and is `E3005` unless the range analysis
proves the first not negative where the operation runs, by the conditions that guard it: `left + first` of a `Count` and
`let first = column - top if column > top else 0` is accepted, as maxon accepts it.

**One type for the values that meet.** The branches of a conditional, the arms of a `match`, and a `try`'s value beside its
`otherwise` value have one type, found from all of them at once as that of a literal's elements is (see "Array and map
literals"), so no order of them chooses it: numbers give the nearest alias that all implement, or the range that they span;
a class beside an interface it implements gives the interface; tuples, collections and instances join part by part, and each
literal and `let` of bare numbers among them is built as the join; and a value with no type of its own (`Reading.denied`,
`Array.create(0)`, a closure that names no type) takes the type that the others give. A branch that is a conditional or a
`match` itself, in parentheses or not, gives its values to the join of the expression around it, and so does one that is a
`try`'s `otherwise` value, so `a if c else (b if d else e)`, `(a if c else b) if d else e` and a `match` of the three have
one type; a refusal names two values at the innermost expression that chooses between them. A branch converts what an element
does not: where one is a float, the join is a float range that holds what each may give (`check.spanningFloat`), constants
and integers among them, and a computed integer is converted as it is stored (`amt() if c else 1.5` over an `amt()` of
`int(0 to 100)` is a `float(0 to 100)`). Such a value goes to any float alias that holds it with no cast
(`3.5 if c else 1.0` is a `float(1.0 to 3.5)`, and a `try` around a cast of it to an alias that holds it is `E3944`); a
`var`, a collection or a type argument that starts from it takes any float, but for a type argument that the place of the
call's result names ("Calls infer"). Arithmetic joins as the range it computes. A
character does not join a number, but one written in a tuple, an array or a map beside integers is its code point, as in a
literal, and `frozen with T` does not join `T`. Where the type is stated (an argument, a return, a
typed head, a field), each branch is read for it and made a value of it, and the result is their join where the type takes
that and the type itself otherwise; where some branch is no value of it, they join as though nothing were stated, and the
place refuses the join. A place of an interface takes the type that the branches join at by themselves, in one box, and
boxes each branch by itself, as what it is, where they join at nothing but the interface, are of two typealiases of one
instance, one would be another kind of number at the join, or one would have to be read again for it: a literal built as
another type (`show([1] if c else amounts())`), or a value that holds an open message. So `show(id() if c else 2.5)` is
given the integer of `id()`, whole, and `show(amount() if c else Level.high)` a `Level`, where `let v = id() if c else 2.5`
is a float and `let v = amount() if c else Level.high` an `Amount`. Values that no one type holds are refused naming both: `E2028` at a conditional, `E3005` at a
`match` and `E3059` at a `try`. A negative number beside one above `i64.max` is `E3005`, naming the negative one first, or
naming the least and the greatest where no two of the values show it (`-1` beside values of two subtypes of an
`int(0 to u64.max)`). A `try` keeps three refusals of its own: a plain integer literal outside the alias of the call's result
is `E3005` (`try score() otherwise 101` of an `int(0 to 100)`), and a float beside an integer result, integers that are all
computed beside a float result (`try price() otherwise amount()`, but not `otherwise (amount() if c else 7)`, whose 7 is
written) and an array beside a view result are `E3059`.

**Subtypes.** A ranged typealias may name a parent after its range, `typealias BlockId = int(0 to u64.max) implements
ElementIndex`, as maxon's does: it is then a subtype of the parent and of every alias the parent implements, and goes
wherever one of them is declared with no cast; `as` converts the other way, with its check. Two subtypes of one parent
are two types, but they meet in an operator and in the branches of a conditional at their nearest common ancestor
rather than being `E3005`, and an operation whose context expects one of them is that one, as any operation is. A
`mutates` parameter takes exactly its type, so a subtype's variable is refused there: the callee could write
any value of the parent. The parent is a ranged typealias, `int`, `float` or `float32` (`E2003`), possibly of another module
(`implements shapes.Index`); the subtype's range lies inside the parent's and is over the same primitive (`E3178`), whether
or not either holds a negative value; a chain that comes back to the alias is `E3091`. The
built-in `Count` is a subtype of `ElementIndex`, and so is `BytePos`, maxon's position in a string's or a buffer's bytes.

### Bit patterns

`typealias Word = bits(64)` declares a raw bit pattern: a hash, a mask, an address. It is an unsigned integer alias of the
width's range (`int(0 to 2^n - 1)`) with maxon's rules for a pattern, which differ from a quantity's where a quantity has a
door that refuses what a pattern admits. The widths are 1, 2, 4, 8, 16, 32 and 64, and any other is `E3148`; a `bits` with
no `(` is the unknown type it names, and a literal below 0 is `E3005` (`Value -1 is outside the range of 'Word'
(bits(64))`).

- `+`, `-`, `*`, `shl` and unary `-` over a bit pattern wrap modulo 2^n of its width and never fail, so they need no `try`
  (the operands are one alias or a literal, as always); `/` and `mod` have their divisor's failure; `not`, `and`, `or`, `xor`
  and `shr` keep the alias, and `shr` fills with zeros. An operation that is given another integer type to produce is
  checked against it as for any alias.
- A comparison of a `bits(64)` with a negative constant reads the pattern as the signed word that a cast to a signed type
  reinterprets it as, as maxon's takes the signed reading of a pair with a negative operand: `w > -1` holds for a `w`
  without bit 63, and `w == i64.min` for the pattern of bit 63 alone.
- A cast to a `bits(64)` from any integer never fails and keeps the bits (`-1 as Word` of a variable is `u64.max`), and a
  cast from a `bits(64)` to an integer type that holds every signed word reinterprets them (`u64.max as Word as Integer` is
  `-1`); a cast to a narrower pattern or to a smaller range is checked like any other, so `bits(64)` into
  `int(0 to i64.max)` fails for a value with bit 63 set.
- A pattern narrower than a word wraps at its own width. Its operations are computed in the 64-bit word and cut to the width:
  `x * y` of two `bits(32)` is the low 32 bits of the product, `-x` and `not x` those of the negation and the complement,
  and a `shl` by the width or more is 0 (`maxon-bin/ir/lower_expr.maxon`, `cutToPattern`; the range analysis gives such an
  operation the whole range of the width, and a `try` on it is as needless as on a `bits(64)`'s). A cast to a narrower pattern
  stays checked (`try x as bits(32)`), and a cast of a pattern to a wider one is free; only a `bits(64)` takes every integer.

### Words of bytes

`Word64`, `Word32` and `Word16` are built-in typealiases of `bits(64)`, `bits(32)` and `bits(16)`: the words that a String
and a ByteArray read from their bytes. `OrderedWord`, maxon's name of the 64-bit pattern that its library reads and writes
by byte order, is the same type as `Word64`: a typealias of it, which stays until its uses move to the new name, so a
value of either goes where the other is expected. A program or a module may declare a `Word64` of its own, as it may a `Count`; its
name then means the declaration.

`text.readWord64(at)`, `text.readWord32(at)` and `text.readWord16(at)` of a String, and the same of a ByteArray, read the 8,
4 or 2 bytes from the byte `at` on as one word of the type of its name. **The word is defined little-endian, and not by the
target's byte order: the byte at `at` is its least significant byte, on every target.** On x64 and arm64, which are
little-endian, it is one load of that width; a big-endian target would compile it as the load and a swap of its bytes, and
`byteSwapped()` of it as a plain load. The interpreter builds the word from the bytes in that order, never by copying the
host's memory (`execLoadWord`), and the IR operation says the same (`LoadWord`, `maxon-bin/ir/ops.tsv`). Each
read is a pair of rows of `maxon-bin/ast/builtins_functions.tsv`, as `Array.get` is: the checked row, which fails with `StringError.invalidIndex`
for a String and `ArrayError.indexOutOfBounds` for a ByteArray unless `at + width <= byteLength()` (`count()` of a ByteArray),
and its twin, which cannot fail and is one load. The twin is the call that the range analysis proves the room of, and then no
`try` is needed (and one is `E3944`); a call it does not prove is `E3057` unless it is `try ... otherwise`, and the message says
what it needs, as `at + 8 <= text.byteLength()`. What proves it is the facts the analysis follows of the count of a collection:
the condition of a loop (`while at + 8 <= size`), an invariant that bounds the offset
(`while at + 8 <= text.byteLength() requires at <= text.byteLength()`), a guard, a copy of the length in a local, the
overlapping read of the tail at `size - 8` where `size >= 8` (and at `text.byteLength() - 8` after
`if text.byteLength() < 8 then return`), a difference (`size - at >= 16`), one guard on the start of a block that covers every
read at the start plus a scaled index inside it (`blockOff + 64 <= bytes.count()` for `bytes.readWord32(blockOff + wi * 4)` with
`wi < 16`: the index lies no further above `blockOff` than the span of the added part reaches), and a `requires at <=
text.byteLength() - 8` of the function that reads. A String's `byteLength()` is followed as an array's `count()` is (the `Measure` column of its row, `isMeasuredType`
of a String, and `lowerPlace` reading the column in place of a method's name), so a `requires` clause may state it,
and `x.byteLength() - 1` after a guard, or a sum with a byte length, needs no `try`. A held `s.startsWith("…")` or
`s.endsWith("…")` of a plain literal puts the byte length of `s` at least the literal's (`rangeNarrowAffix`), so
`if text.endsWith("\n") then text.sliceBytes(0, endPos: text.byteLength() - 1)` needs none either. The requirement is one that takes the width
of its row (`requiresRoom`, `Width`: argument 0 plus the width at most the count), which a later write of a word reuses.
Every count and length a door gives lies below 2^62, whatever its type says (`Count` is `int(0 to u64.max)`): a count is of
elements a buffer holds, a byte at least each, and no 64-bit target addresses 2^62 bytes (`ast.maxElementCount`). The
analysis knows it of the count of a collection it follows as a place, and of the result of every call whose row reads a count
or a length (`Measure` `count`, or `length` for `String.count()`, `Character.byteLength()` and a view's `count()`), whatever
the receiver is (`lengthBounded`), so a sum of a length and a small offset, or of two lengths, needs no `try`, as
`name().byteLength() + 2` or `i + 2` after `if i < text.count()`. A collection of the program or the library states its bound in
the type its count returns, as maxon's `Map.count()` returns `EntryCount`, `int(0 to 9223372036854775808) implements Count`
(see "Where it differs from Maxon" in DIFFERENCES.md).
A read inside a String that holds its bytes in its two words (up to 15 bytes) reads them from the frame box that `strbytes`
spills them to, which a loop does once, before it.

`byteSwapped()` of a `Word64`, a `Word32` and a `Word16` gives the same type with its bytes reversed: `bswap` of the 64-bit,
`bswap` of the 32-bit register and `rol r16, 8` on x64, `rev`, `rev` of a `w` register and `rev16` on arm64, the bits above the
width staying 0. A big-endian word is read as `text.readWord32(at).byteSwapped()`.

A ByteArray is written by words as well (a String's bytes never change): `bytes.writeWord64(at, value: w)`,
`bytes.writeWord32(at, value: w)` and `bytes.writeWord16(at, value: w)` write the 8, 4 or 2 bytes of a word of that type over
those from `at` on, its least significant byte at `at` on every target, as `readWord` reads it, and `bytes.appendWord64(w)`,
`appendWord32` and `appendWord16` add its bytes in that order after the last; a big-endian word is written as
`bytes.writeWord32(at, value: w.byteSwapped())`. A write is a pair of rows as a read is, on the same requirement (`requiresRoom`
with its `Width`): the checked row fails with `ArrayError.indexOutOfBounds` unless `at + width <= count()`, testing the first and
the last byte as a read does, and the twin, which the range analysis proves, tests nothing; each changes no count (`countKeep`).
An append only grows the count (`countGrow`), which the analysis follows as a push's. The checker holds all six to an array of
bytes (`checkWordReadArgs`). A write is the runtime entry `rt.bytes.writeWord` and an append `rt.bytes.appendWord` in its
little-endian order, the entry the library's ordered append calls (`maxon-bin/ir/words.maxon`). A write becomes, in a native
build, the read of the array's buffer and one store of the width at the buffer plus `at` (`opt/buffers.maxon`; `mov` of 16, 32
or 64 bits on x64, `strh`, `str w` and `str x` on arm64), so a loop that only writes words and elements reads the buffer once,
before it. The backend writes an append in place where the width is a constant (`ir.writtenInPlace`, `emitCallRuntime`): it
loads the length and the capacity,
calls the entry only where the length plus the width of the store passes the capacity (a literal of 3 bytes is stored as 4), and otherwise stores the new length and the word where
the old length ended. Eight appends of a 4-byte word into a new 32-byte array take 8.2 ns where the library's
`appendOrderedWord`, which called the entry for each, took 23.5; it now takes the same path.

`bytes.appendString(text)` adds the UTF-8 bytes of a String after the last (`rt.bytes.appendStr`), with no array made of them. The
parts of an interpolated literal go straight into the array, each text by that entry and each integer's digits by
`rt.bytes.appendDecimal`, with no String made of the literal: `out.appendString("{path}:{line}:")`. The literal text between them, or a
literal alone, is written in place as one word append where a word holds it. Every part is computed before
the first is added, so a part may read the array, and a `try` in one that fails leaves the array as it was. The checker holds it to
an array of bytes as it does the word appends. `bytes.append(text.toByteArray())` is lowered the same way.

### Floats

`typealias Ratio = float(0.0 to 1.0)` declares a float alias: its bounds are float or integer literals or `f64.min`,
`f64.max`, `f32.min` and `f32.max`, and it includes both. `FullRangeFloat` (`float(f64.min to f64.max)`) is built in and
holds every double, the infinities and NaN among them. A float is an IEEE-754 double, maxon's: a literal has a point
(`1.5`, `2.0`, `1.5e3`; `1e3` is an integer), and one past `f64.max` is `E2011`.

- A float literal is a constant, and constant arithmetic folds as the hardware would compute it; a constant fits any float
  alias whose range holds it (`E3005` names the value otherwise), and `as` of one that fits cannot fail, so it takes no
  `try`. An integer constant where a float is expected is its
  double, and an integer beside a float in `+ - * /` or a comparison converts; two different float aliases are `E3005`.
- Any other float operation gives `FullRangeFloat`, which fits any alias of the whole range; a narrower alias takes it
  through `as`, which fails with `overflow` where the value may lie outside (`try x as Ratio otherwise 0.0`), and so does a
  `return` that converts. A float never becomes an integer implicitly (`E3009`) or by `as` (`E3009`): `trunc` does. As in maxon, a value of a float alias where an integer goes, and a float operand of a `__Builtins` intrinsic, are a mismatch (`E3005`) rather than a lossy conversion.
- `/` is IEEE-754's and never fails, so it needs no `try`: `x / 0.0` is an infinity of the sign of x and of the zero, and
  `0.0 / 0.0` is NaN, as constants fold and as the hardware computes. `inf` and NaN are ordinary values, and a comparison
  with a NaN holds only for `!=`. `-x` flips the sign bit. There is no float `mod`.
- The built-in functions `trunc(x)` (a `FullRangeInt`, toward zero, and an integer `x` itself, with its type, as maxon's:
  there is nothing to truncate, and a double would lose the bits past its mantissa), `round` (ties to even), `floor`, `ceil`, `sqrt`,
  `abs`, `min(a, b)` and `max(a, b)` take their arguments by place, as maxon's do (`E2067` for a label). `min` and `max` of two
  integers are an integer (see "Where it differs from Maxon" in DIFFERENCES.md): compared in the word that holds both, as an operator's operands
  are, two aliases with no common ancestor refused as an operator's are (`E3005`), and the result of the operands' alias or,
  with none, of the exact range of the smaller or the larger (`maxon-bin/check/floats.maxon`, `callPick`).
  A float `trunc` needs an overflow handler unless the declared bounds or a constant prove it fits `FullRangeInt`.
  NaN, infinities and values outside [−2⁶³, 2⁶³) overflow. A constant that overflows is a compile error.
- A float prints in maxon's notation: the shortest decimal that reads back as the same double, always with a fraction and
  never with an exponent (`100.0`, `0.1`, `-0.0`, `inf`, `nan`); a diagnostic writes maxon's notation (`2.5`, `1E+20`).

The compiler has no floats of its own, so `maxon-bin/ast/floats.maxon` computes on the 64 bits of a double with exact integer
arithmetic: a value is a ratio of big integers times a power of two, rounded once, ties to even. It reads literals, folds
constants, runs the interpreter's float operations and writes the text; `runtime/floats.maxon` writes the text natively.
A literal is kept as the double nearest it and the side of that double that it lies on, which decide the nearest 32-bit
float too, with no second rounding (`maxon-bin/ast/singles.maxon`, `roundedSingle`).
Both find the shortest digits with `runtime/floatdigits.maxon`, one text that the compiler holds a copy of: integer
arithmetic on words over a table of 128-bit powers of ten, which `tools/gen/floatpowers` computes, giving the fewest
significant digits that read back as the double and, among those, the nearest. Natively a float is in an xmm register,
computed with SSE2 (and SSE4.1's
`roundsd` and `blendvpd`) on any of `xmm0` to `xmm15`, and passed to and returned from a call in one (see "Floats across calls" in COMPILER.md); it is
a word like any other in memory, and to the integer operations that read its bits (negation, `abs`), which `movq` moves
it to (see "The machine IR" in COMPILER.md).

### Errors of the program

A failure that a caller should handle is an error: a case of an enum that implements the built-in interface `Error`, or a
value of a union that does, which carries the data of the failure. A function or an interface's method declares the one error
it throws after its `returns`, and fails with `throw`:

```maxon
typealias Amount = int(i64.min to i64.max)

enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

enum AppError implements Error
	badInput
end 'AppError'

function parseDigit(s String) returns Amount throws ParseError
	if s.byteLength() == 0 then throw ParseError.empty
	return match s 'digit'
		"0" gives 0
		"1" gives 1
		default gives -1
	end 'digit'
end 'parseDigit'

function forms(text String) throws AppError
	let a = try parseDigit(text) otherwise 0 // the value on a failure
	let b = try parseDigit(text) otherwise return // or a return, a break, a continue
	let c = try parseDigit(text) otherwise throw AppError.badInput // or a throw of another error
	let d = try parseDigit(text) otherwise panic("not a digit")
	try parseDigit(text) otherwise ignore // a statement drops the error and the value
	let f = try parseDigit(text) otherwise (failure) 'refused' // a block handler, which leaves here
		print("not parsed: {failure == ParseError.empty}\n")
		return
	end 'refused'
	try 'both'
		let n = parseDigit(text) // no try in the block
		print("{n}\n")
	end 'both' otherwise (e) 'failed'
		match e 'kind' // the handler matches on the error it names
			empty then print("no input\n")
			invalidSyntax then print("not a digit\n")
		end 'kind'
	end 'failed'
	print("{a} {b} {c} {d}\n")
end 'forms'
```

- A call of a function that throws, and of an interface's method that does, is covered by a `try` (`E3057`). What stands
  after a `try` is any expression in which something can fail, in every form of it, and one in which nothing can is
  `E3944`; only a statement written without `try` is held to being a call (`E2001`, `E2015`). A `try`
  covers its whole expression, and a `try` block its whole body, except what a `try` inside covers with an `otherwise`
  of its own. A `throw` needs no `try`: it goes to the handler of the `try` block around it, or out of the function.
- **Calls that never come back.** A function diverges when it states no `throws`, writes no `return` or `throw` anywhere (a
  closure in it included), and every path through its body ends in a `panic`, a call of a built-in whose row of the
  built-in tables says `diverges` (`Process.exit`, and the runtime's `__Raw.exitProcess`) or a call of another
  function that diverges, of its module or of another (see "Where it differs from Maxon" in DIFFERENCES.md); it always throws when it states a
  `throws`, writes no `return`, and its last statement is a `throw`. A call statement of the first, in any form (`fatal(9)`,
  `cli.fail("bad")`, a sibling method's `abandon()`), or a `try` statement that passes on the failure of such a call of the
  second (`try abandon()`), ends its block as a `panic` does: a function that ends in one needs no `return` (`E3013`), a
  handler that ends in one leaves, the statements after it are dead, and past an `if` whose block ends in one the
  range analysis knows the condition was false (`if n < 16 then fail(n)` leaves `n - 16` needing no `try`). A call of the first is also a value of any type,
  as a `panic` is, so it can be an `otherwise`'s value (`try parse(s) otherwise fail("not a number")`). The declare stage
  sets the facts on the function's entry (`FuncFacts.diverges`, `alwaysThrows`): what the body shows alone, then, until a
  round finds no more, a function whose paths end in calls of ones already found (`check.inferDiverging`), reading a call
  written with a function's name, bare or after its module's, or after the built-in type whose row it is; the check of the body marks the statement
  (`ExprStmt.Diverges`). The fact travels to other modules in the entry, so in the module's surface digest and the build cache.
- **Proven accesses.** A `get` or a `set` of an `Array` or a `FixedArray`, and a `remove` or a `swapRemove` of an `Array` (a call whose built-in
  row says `Requires`), whose index the range analysis proves below the collection's count, and a `first`, a `last` or a `pop`
  of an `Array` the analysis proves is not empty, and a `slice(start, endIndex: e)` of an `Array` whose run it proves inside
  the array (`requiresRange`: `start` at least 0, `start <= e` and `e <= xs.count()`), cannot fail: it compiles to its twin
  that cannot (`ast.provenTwin`), the access with no compare and no failure block, and needs no `try`. A proven `pop`, `remove` or `swapRemove` moves the count down by exactly
  one, so `if xs.count() >= 2` proves two pops and `while not xs.isEmpty()` a pop each iteration, and a `push` moves it up by
  exactly one, so a count nothing bounds is at least 1 after one; a checked one moves it down by an amount not known, which is
  true of both its exits. The analysis follows
  the count of an array that is a local, or a field of one to depth 2, or the element that a `get` at an index held in a
  local reads (`lists.get(l)`, a step of the place, so `lists.get(l).count()` is `count(lists[l])` until `lists` or `l`
  changes: `if i < lists.get(l).count() then return lists.get(l).get(i)` is proven; a get that was evaluated before `l`
  changed, in the same expression or by a `let` bound to what it lends, names no place after it), as a place (`count(xs)`), which `xs.count()`
  reads, a comparison relates to an index (`i < xs.count()` gives `count(xs) - i >= 1`) and `isEmpty()` narrows; a call
  that changes the array moves or forgets it by the row's `Count` effect, and anything else that may change the array
  forgets it. A side of a comparison may be a place moved by a constant (`i + 1 < xs.count()` gives `count(xs) - i >= 2`
  and narrows `i`), a binding or an assignment of one relates the local to it (`let n = xs.count()` makes `n` equal to the
  count until either changes, `j = i + 1` puts `j` one above `i`), and `i = i + 1` moves what is known of `i` by one instead
  of forgetting it; none of this holds of a `bits(64)` pattern, whose sums wrap. Every form that binds a value keeps what is
  known of it: a `let`, an assignment, the name of an `if let`, a payload that an arm binds, and an argument or an index
  written in place. A `try` with a value after its `otherwise` gives what is known both of what it covers and of that value,
  as the arms of a conditional or a `match` do, each as the state it was computed in knew it, which for the fallback is the
  state at the failure; one whose handler leaves gives what is known of what it covers (`check.rangeBranches`). So after
  `let last = try xs.count() - 1 otherwise return`, `xs.get(last)` is proven, and after `k = try k - 1 otherwise k` a `k`
  below a count is still below it; `try xs.count() - 1 otherwise 0` proves nothing of an array that may be empty. This holds
  of an integer, a run of a table's keys, a table and a side table. A question of how far apart two places are
  follows chains of relations of any length, adding their gaps, and an operand of an arithmetic or an
  index is cut by its relations to places whose spans are known: an index below a count is below 2^62, so `i + 1` cannot
  overflow, and `n - 1` cannot go below 0 where `n` lies above an index. An index may be a place moved by a constant
  (`xs.get(i + 1)`, `xs.get(n - 1)`). A requirement on two arguments asks how far one lies above the other
  (`check.rangeGapBetween`): the larger of what their spans give and, where each is an exact place moved by a constant
  and neither place changed since the arguments were evaluated, the places' least gap by the relations moved by the two
  constants, so `slice(i, endIndex: i + 4)` and `slice(a, endIndex: b)` after `if a <= b` are ordered. A `for i in a upto b` whose bound `b` is a count or a local, or one moved by a
  constant, that the loop's body only raises or leaves alone (a `var` it does not assign, an array it pushes to) gives its
  body `b - i >= 1`, and a start `a` that the body only lowers or leaves alone gives `i - a >= 0`; what is known where the
  loop is entered stays at its top unless the body may falsify it ("Checked arithmetic"). What is known of how two places
  compare is given up only where one of them is written, or may be, however many others the code relates before or after
  (`check.Comparisons`). A branch that can never run is checked
  like any other, as if nobody knew that it never runs: the test holds there, beside the first of these that it does not
  contradict (`check.rangePastTest`). All that was known but how the two places that the test compares lie to each other, the
  one declared later leaving the other's group where they were a constant apart; of several comparisons the test makes,
  the one whose later declared place comes earlier is forgotten first. All comparisons, the places tested starting
  from their types. Where each of these leaves the test no value, no value meets it by itself: all that was known holds,
  without the test, and the counter of a loop lies at or above its start, and below its bound where that leaves it a value.
  So with
  `let level = 0 as Count`, `if level > 2 then print("{xs.get(i)}")` is proven where `i < xs.count()` is known, and is `E3057` where it
  is not. The same holds of the bounds of a loop that never runs and of the pattern of an arm that none
  takes; code past a loop without an end keeps what the loop's top knows. Such code changes nothing of what is known where a path
  does go. Every rule is checked by brute force against what the operations do to
  values (`maxon-bin/check/rules.maxtest`). An access that is not proven where no
  `try` covers it is `E3057`, which says what it needs (`'xs.get(i)' needs i < xs.count()`) and names the guard and the
  `try` that would give it (`'xs.pop()' needs xs.count() > 0`); a slice names the facts of its run that are not known
  (`a <= b`, `b <= xs.count()`). Of a collection whose count the analysis does not follow (a module's constant, a call's
  result), it names no guard, which could prove nothing, but the `try` and a local to bind the collection to and guard. Nor does
  it of an index that is no place moved by a constant (`n * 2`, a call, a conditional), of which a comparison says nothing: it
  has the index bound with a `let` first, and that guarded. A `try` that covers nothing that can fail, as one that covers only proven accesses, is `E3944` (see
  "Checked arithmetic").
  A `for x in xs` (and a `parallel` one) over an array, a fixed array or a view reads each element by its proven form, as
  `for i in 0 upto xs.count()` with `xs.get(i)` does: its index is below the count it tests at each trip, of a collection
  the ownership pass keeps the body from changing (`arrayLoadProven`); so do the loops a built-in runs over an array's
  indexes (`contains`, `==`, a copy of a run), so the natural spelling is the one with no check.
- What leaves the function, through a `try` without `otherwise` or a `throw`, must be the error the function throws:
  `E3059` otherwise, also where the function throws nothing; convert another error with `otherwise throw`. Where what
  fails so is an operation's range (an arithmetic, a cast, an index, a conversion at a return), `fix` gives the
  operation a `try ... otherwise panic(...)` of its own, as it does where no `try` covers one. A handler
  that names the error (`(e)`) takes the one error its block's calls and throws fail with, must `match` on it (`E3084`) unless it is the terminal `otherwise (e) panic(...)` or `otherwise (e) throws ...`,
  and refuses anything else that fails in the block (`E3991`), which a `try ... otherwise` of its own handles instead. A
  `try` block's handler without a name catches every error; a `try` expression and an `if try` cover one error type
  whatever their handler (see "Errors of the program").
- A conditional try, `if let x = try call() 'label'` (`if var x` for a binding that may be assigned), `if let _ = try call() 'label'`
  (`if var _`) for a result that is dropped where the block starts, as `_ =` drops it, and `if try call() 'label'` for
  what gives no value, runs its block only when what it tests succeeds, with the value bound there. What is tested is any
  expression in which something can fail, the `call()` of these forms standing for it. An `else (e) 'label'`
  block, whose `(e)` is optional, runs when it fails, and `e` has the one error it fails with, which need not be
  matched; with no `else` the failure is dropped, and the enclosing function need not throw. `if try` over what gives
  a value is `E3124`, and `if let _ = try` over what gives none is `E3059`, as the bound form is. What is tested is covered by the statement as by a `try ... otherwise`, but the blocks are not. Its `else` may be
  another `if` instead of a block, a conditional try or a plain one (`end 'a' else if let b = try other() 'b'`), which names no
  error, and a plain `if`'s `else` may be a conditional try too, as in maxon. An await of a promise is one such
  expression (`if let x = try await p 'ok'`): the promise's failure goes to the `else`.
- A block handler, `otherwise (e) 'label'` or `otherwise 'label'` with the block on the lines after it, ends with `end
  'label'` and stands as a statement, as the value of a `let` or a `var`, on the right of an assignment, and after a
  `return`. The `e` it binds has the one error the `try` covers (a second error type is `E3991`), and need not be matched. A handler that leaves (a `return`, `throw`, `break`, `continue` or `panic`
  on every path) gives the `try` its expression's value; one that runs off its end gives none, so the `try` is a
  statement of its own, or what a closure that gives nothing gives (`E3059`, as for `otherwise ignore`). A block handler may stand inside brackets, as in an argument or a
  constant (see "Layout").
- **A try before an assignment's target** covers the call that lends the place and passes its failure on before anything
  is written: `try nodes.get(key).visited = true`, where `get` is a `mutates self` method that throws and lends the node
  (see "Ownership"). The target is a field or an element of what the call lends; a try with an `otherwise` there is
  `E2001`, since a handled failure leaves no place to write (a try block around the assignment handles it), and so is a
  try before a variable, which covers no call. The value is computed as any value, with a try of its own where it can fail.
- `throws` names an enum or a union, and not an interface or anything else (`E3113`); a value that is neither cannot be
  thrown (`E3005`). `otherwise ignore` gives no value, so its `try` is a statement of its own, or what a closure that gives
  nothing gives (`E3059`).
- An error comes back from the call as a value: the function returns it beside its result, its case plus 1 in a
  register and 0 for none (`rdx` in the executable), and the call is followed by one branch on it. There are no unwind
  tables and nothing is allocated for an error of an enum; a failure drops what it leaves as any other exit does.
- An error of a union that carries payloads comes back in that register as the union's value, where 0 means none: the
  address of its box, or its tagged word. A union held in one word as its one payload's number, enum or `bool` comes back
  as that word plus a bias that makes it nonzero, and one held as its payload's address, as `String` words, as a number
  and the index of its case, or as a number that fills 8 bytes is thrown in a box of its own, since 0 would say no failure
  or two words do not fit
  (see "The IR" in COMPILER.md). A case with no payload of any of these is thrown with no allocation. A `throw` of a value moves it out of
  the function, and the caller owns it from the call. A handler that names it (`(e)`) owns the
  value as a local of its block, which it may `match` on (the payloads are borrowed there), pass on, wrap
  (`throw Outer.wrapped(e)`) or `throw e` again; every other handler (`otherwise 0`, `ignore`, a `try` block with no name,
  an `if try` with no binding) drops it where the failure leaves. `throw` moves its value, as `return` does, so throwing a
  field that stays in use needs `.clone()`.
- A generic function, or a function of a generic type, that throws a union over its type parameters (`throws Fail with T`)
  fails at a call with that union at the call's type arguments: `Bag.refuse("eight")` and a method of a `Bag with Count` each
  give their handler a `Fail` whose payload is of the instance's type.
- A built-in that can fail throws maxon's error enum for it, which the stdlib declares: `ArrayError` for
  the collections (see "Primitives"), and the errors of the OS functions (see "The OS"). Its call is covered by a `try`
  like any other, and its failure takes the same register and branch.

### Checked arithmetic

An integer operation that can fail says so. Its failures are the cases of the built-in error enum `ArithmeticError`, which
is an error like any other (see "Errors of the program"):

| Case | Of |
|---|---|
| `overflow` | `+`, `-`, `*`, unary `-`, `shl` and `not` whose result is past the range of its type (the type the context expects, or else the 64-bit word, see "Integers"), `i64.min / -1`, and an `as` whose value is past the target's range |
| `divisionByZero` | `/` and `mod` by 0 |
| `negativeShift` | `shl` and `shr` by a negative count |

An operation that can fail must be covered by a `try`, or it is `E3057`, which names how it can fail and a condition
that would rule it out:

```maxon
function sums(a Count, b Count, c Count) returns Count throws ArithmeticError
	let q = try a / b otherwise 0 // the value on a failure
	let r = try a / b otherwise return 0 // or a return, a break or a continue
	let s = try a / b otherwise panic("b is 0")
	let t = try a / b // passes the failure to the caller
	var total = 0 as Count
	try 'calc'
		let p = a * b // no try in the block
		total = total + p / c
	end 'calc' otherwise (e) 'failed'
		match e 'why' // e is the ArithmeticError
			overflow then print("overflow\n")
			divisionByZero then print("division by zero\n")
			negativeShift then print("negative shift\n")
		end 'why'
	end 'failed'
	return total
end 'sums'
```

- A `try` covers every operation in its expression, and a `try` block every operation in its body, except what a `try`
  inside covers with an `otherwise` of its own. A call of a function that throws can fail too.
- **A `try` expression and an `if try` cover the failures of one error type**, whatever the handler (`otherwise <value>`,
  `panic`, `ignore`, `return`, `break`, `continue`, `throw`, a block with or without `(e)`; `if try` with or without
  `else (e)`). A failure has the type of its source: a call's or an await's declared `throws` (an awaited send and its reply
  are one failure), `ArithmeticError` for arithmetic and a narrowing numeric cast, `ArrayError` and the like for an access
  the range analysis does not prove, `CastError` for an interface recovery, and the thrown value's type for a `throw`.
  Several operations of one type are one `try` (`try total * 10 + d as Number otherwise panic("overflow")`, or a function that
  `throws ArithmeticError` followed by a cast). A failure of a second type is `E3991`, at the second source, naming both
  expressions with their types: one of the two is given a `try` of its own, as `try (try f() otherwise ...) as T otherwise ...`,
  or `let p = try h.ask() otherwise ...` before `try await p otherwise ...` for a send and its reply, and a `throw` a `try`
  block of its own. `try (try f()) as T otherwise h` is still `E3991`, since the inner `try` passes its error to the outer
  handler. The refusal depends only on the failures the range analysis leaves, so a sharper
  analysis can turn an `E3991` into an accepted program and never the reverse. A `try` block whose handler names no error takes
  every error. `E3059` keeps its own meaning: an error passed to the caller, or thrown, that the function does not throw.
- A `try` with no `otherwise`, and a `try` block with no handler, pass a failure to the `try` around them, or with none
  to the caller: only a function that throws the failure's error has one (`E3059` otherwise, and in a constant, a field's
  default and a behaviour's body), so an operation that can fail in a function that throws another error is covered by a
  `try ... otherwise`, as `try a / b otherwise throw AppError.badInput`. A handler that names a program's error refuses an
  operation that can fail with `ArithmeticError` (`E3991`); the handler of a `try` block whose body fails only by its
  operations names the `ArithmeticError`. `main` cannot throw; a method throws exactly when the interface's signature does (`E3016`).
- **A `try` that covers nothing that can fail is `E3944`**, whatever it covers: an operation the range analysis proves
  cannot fail, an access it proves inside its collection, or a call of a function that does not throw. The code would
  say a failure is possible where it is not, and its handler would be code that never runs. It is the same for a `try`
  block (nothing in its body can fail), an `if try` (its call cannot), and a `try` with no `otherwise` that passes on
  nothing. A `try` inside another that covers something that can fail does not excuse the outer one: each is judged by
  what it covers itself, a `try` with an `otherwise` taking what is inside it. What the analysis learns from a condition
  or from an operand it learns as if a `try` that covers nothing, and its handler, were not there, at the top of a loop too
  and in what it refuses before the `try` (a loop's invariant at a `continue` that only that handler would break holds), so removing
  one makes no code unreachable that was not, but where an operation on the value of the `try` has a wider type for its
  handler's value (`(try n mod 1 otherwise 8) + 1`). It is refused in the value of a constant, a static `let`, a raw value
  or a field's default as in a body. `fix` removes the `try` and its handler
  (a try block's `try` line, its `end` and its handler, keeping the body: the handler never runs, so nothing it holds
  is lost). An `if try` becomes its call, bound to its name where the block reads it, and the statements of its block,
  its `else` dropped (an `else if try` keeps its block, as the block of the `else`), and what then follows a `return`,
  `break`, `continue` or `throw` goes too (`E3071`). A name that a moved statement binds and the function spells
  elsewhere takes a number. A `try` block or an `if try` that binds a value tied to its scope stays a block, where more of
  the block around follows and it does not always leave, and so does one whose names cannot be respelled: `if true`, with
  an `else` that panics, which keeps every fact and every value where it was. A value that is or holds a view, a cursor or
  a function value holds a borrow until its scope ends, and one that is or holds a promise, a `Reply`, an interface value,
  a record with a drop of the library's own or a type parameter may be seen to be dropped there. There is no fix for an
  `if try` that binds such a name and never reads it. A statement that would be no call takes `_ = ` where what the `try` covered does something.
  One that does nothing goes, as does a discard that is `E3067`, and where it is all of its block, which may not be
  empty, what holds the block says the same without it: an `if` goes, or keeps a condition that does something as
  `_ = `, or runs its `else` under the opposite condition; an `else` goes; a loop `continue`s; a match arm `break`s; a
  handler block becomes `ignore`; an `if try` becomes the `try` of its call. There is no fix where such a statement is
  all of the handler of a `try` block, or of the block of an `else if try` that has an `else`; nor where the change would
  take a comment. A sharper
  analysis therefore refuses programs the older one accepted, and every commit that sharpens it removes the `try`s it
  makes needless with `fix`, as the conversion of maxon's code does. The error is reported only for a module with no
  other error, since the proof takes the rest of the program to be right, and not for code the analysis proves
  unreachable. What its handler would need a guard for is not reported: the handler goes with the `try`. A generic body is analysed once, with its type parameters unknown, so a `try` that a body needs is
  needed in every instance, including one whose types could not fail.
- `maxon fix` covers an operation that can fail where no `try` covers it with a `try` that passes the failure to the
  caller where the function throws that failure's error itself, as the program would write, and otherwise with one that
  panics (`otherwise panic("out of range")`), a failure the program did not expect.
- A failure drops only what was computed inside its own `try`: values computed before it, for a call or a literal that
  has not run, stay in flight while the handler runs, and each way out answers for what it leaves, a `throw` down to what
  the `try` that catches it leaves, or everything where it leaves the function, a `return` everything but its own operand,
  `break` and `continue` what came into flight since the loop or `match` they leave, and a `panic` nothing. A literal
  takes its parts as a call takes its arguments: what a value moved into an argument or a part lent may be read by the
  later ones and in their handlers, and is stale past the call or the literal that takes it, and past the exit that drops
  it (`E3186`). An error thrown may not borrow from a value that is dropped before the error is handled (`E3927`).
- What a failure drops is the temporaries and locals made between it and where it is caught, and the values computed there
  for a call, a record or a union that never runs (`ir.Lowerer.pending`, `ir.atTryStartBegin`). A failure that a `try`
  with no `otherwise` passes on is a throw, and a handler block and its one-line form get one verdict. An exit that leaves
  a value that cannot be dropped is `E3919` (`check.requireFlightKept`): in `take(Token.make(), n: try risky() otherwise 0)`
  the token is still taken, and `otherwise return 0` there is refused. The ownership pass follows each failure to where it
  lands, so a value moved before a failure may be gone in the handler (`E3102`). An exit that drops a value while a
  coroutine still reads what it lent is `E3186` (`check.withFlightEnded`). A handler runs where its expression failed, so what
  that expression would have given is not in flight there, and the arms of a `match consumes` take its subject apart, so
  the subject is not in flight in them: the handler of `let b = try open(2) otherwise ...` may end an `a` opened before it
  with a destructor that can fail. In a `test`'s body, a failure that no handler catches, a bare call's, a `try`'s or a
  `throw`'s, ends the test and asks nothing of what it leaves, a value in flight among it, no `E3919`, `E3212` or `E3213`,
  nor of what its error borrows, no `E3927`, since a failed test is the last that its process runs; it is `E3186` where a
  coroutine still reads what a value in flight lent, since the coroutine runs on past the drop. In the body of a
  `parallel` loop a failure ends its iteration, and the ones below it run on: what the iteration began is checked as in a function, for a bare call, a `try` and a `throw` alike,
  and what the test began before the loop is asked nothing. The iteration drops the error of a failure that no handler
  catches before its locals end, so that error may borrow them, and it must be `Droppable` (`E3919` at the loop,
  `check.requireLoopError`; see "The parallel loop").

**Guards.** The range analysis (`maxon-bin/check/ranges*.maxon`, with `spans.maxon` and `accumulators.maxon`) proves most operations safe, and those need no `try` and
compile to no check at all: lowering emits only the checks it leaves (`ArithInfo.fails`). It is one walk over each function,
and knows:

- the span of each integer local: its type's, narrowed by what is assigned to it and by the conditions that guard the
  code (`if b != 0`, `while i < n`, the `else` of an `if`, the code after an `if` whose block returns, breaks or
  continues, the right operand of `and` and `or`, the branches of `x if c else y`, the arms of a `match` on ranges),
  and a `for` variable's bounds;
- the span of a field up to two deep (`c.n`, `self.total`, `p.pos.x`) that a condition narrowed;
- that one place is at least another (`a >= b`, `a > b`), which `a - b` reads, and how far above it, as a constant says
  (`a >= b + 8`, and `a - b >= 8`, a difference of two places that cannot fail compared with a constant or a span). A
  place that a conditional expression or a `match` gives, `let w = at if at + 8 <= size else size - 8`, lies as far below `size` as
  each arm that gives a value puts it, as the branches of an `if` that assign it do, so `size - w >= 8`;
- a constant's exact value.

What is known where a loop is entered stays known at its top unless the loop's body may falsify it, and a place loses
what is known of it when it is assigned, passed to a call that may change it, reached by a change of what a call lends of it
(below), or captured by a closure that borrows it to change it (the closure changes it whenever it is called, and the ownership pass lets nothing read it while the closure
lives), so no loop is walked twice (but see accumulators, below); an expression says nothing of a place that it changes
itself, whether it is a condition, as in `if a > 5 and reset(a)`, or a value that something takes, as in
`let last = xs.count() - (1 if emptied(xs) else 1)` (`rangeOffsetOf`, which is told when the expression began). What a path
wrote counts wherever the path goes on: a handler of a `try` that throws to a `try` around it, in a statement or in the same
expression, or that breaks or continues, has changed what it wrote in the code after, and only one that ends in a return, a
panic or an error of the function has not (`check.forgetWalked`). Before a loop is walked, a scan of its body (and a `while` loop's condition) notes
every way the walk would see a place change, by the same classifier (`maxon-bin/check/loops.maxon`): an assignment, a
`mutates` argument, a receiver a call takes to change (by its row's `Count` effect, or a change of everything
in it), of a written call or of one the code makes with no call syntax (an interpolation's `toString`, and the `current` and
`advance` that each pass of a `for` makes on the cursor it walks), a closure made that captures a local to change it, a walk of a drain, in the loops nested in the body too; a
call of a function value and an `await` are opaque and forget whatever may be assigned. At the top, a local the
body writes has its type's span again; a count the body only grows keeps its lowest and the relations it lies above, one
it only shrinks its highest and the relations it lies below; anything else the body touches, or that holds or lies inside
what it touches, is forgotten. The effects are summed over every statement whatever path runs it, so what is kept holds
at the start of every iteration, after the body's end and after a `continue`: one scan decides the top, with no
iteration.

A change of what a call lends (`t.list().clear()`, `far(t.pos())`, `t.wrap().nodes = v`), through any chain of lends, fields,
elements and tries, is a change of the receiver the place lies in. The walk, the scan of a loop's body and the inference of
the flags of a function ("Tables") ask one place what it changes (`maxon-bin/check/changes.maxon`, `changedParts`, over
`lentPartOf`). An element that a collection's `get`, `first` or `last` lends, or that `for mutates` or a parallel loop lends its
variable, is some element of the collection, so what is known of every element goes and the collection's count stays. A
method of the program or the library says only that the place lies somewhere in its receiver, so what is known goes of all of the
receiver that may lie in a value of the changed type: of every count where the type can hold a collection or a String, of
every integer where it can hold one, of both where it holds a value the check cannot see into (a type parameter, an interface
value, a function value). A change that only grows a table (`t.table().push(v)`) keeps the receiver's keys. A read through a
lend forgets nothing.

A counter of a `while` loop keeps a bound at the top too (`rangeCountersAtTop`): a local integer that the condition bounds
from above, `i + k < bound` or `i + k <= bound` (k a constant of 0 or more, or a local known to be one that the loop leaves as it is, the sum under a `try` that panics on a failure,
or one side of an `and`), and that the body changes only by steps up, `i = i + c` with c a constant of 0 or more (under
such a `try` or not), outside any loop inside it, in an if or not. A trip runs only where the condition
held at its top, so at the top of the next the counter lies at most at the bound's highest less k, less one for `<`, plus
the steps' constants, joined with where it was entered: `while i + 2 < toks.count()` with `i = i + 1` in the body needs a
`try` on neither sum. A change of the counter of any other form, a step in a loop inside, or an opaque effect leaves it its
type's span, as above. So does a bit pattern whose sums wrap: a counter of a `bits(n)` keeps the bound only where that highest, and `k` more
than it, is a value of the width (`mayWrapIn`).

A `while` loop may state an invariant after its condition, `while lo < hi requires hi <= xs.count() 'search'`: comparisons
joined by `and`, each with `<`, `<=`, `>`, `>=` or `==` between sides that are an integer place or a count, moved by a
constant or not, or a constant (anything else is `E3945`). The analysis proves it where the loop is entered, at the end of
the body and at each `continue` that repeats the loop, from what it knows there; a comparison it cannot prove is `E3945`,
which names it and the point, and whose fix takes the invariant out. So it holds at every top, which knows it beside what
the body cannot falsify, and so do the body and the code after a loop that ends by its condition (a `break` leaves with
what it knows where it breaks). It is never evaluated when the program runs. A midpoint `lo + (hi - lo) / 2` of two places
that the analysis knows have `hi - lo >= 1` lies from `lo` to `hi - 1`, so its sum cannot fail, and a binding or an
assignment of it is at least `lo` and below `hi`; `(lo + hi) / 2` is not one, as its sum may overflow where the midpoint's
does not. A write of a place keeps what two relations through it said of the places on either side (`hi = mid` keeps how
far `mid` lay below a count that `hi` was at most), and a binding or an assignment `v = w + c` gives `v` each relation of
`w`, moved by `c`. A count nothing else bounds is below 2^62 on either side of a comparison, so `i + 3` cannot overflow
where `i < xs.count()`. A binary search, a reverse from both ends, two pointers and a stride need no `try`
(`tests/run/while-loops-that-require-an-invariant-and-midpoints-run-with-no-check.maxon`).

**A function may state preconditions** as `requires` clauses at the end of its header, after `where` ("Layout" says on
which lines they stand), several clauses all holding, each a conjunction like a loop invariant's: `<`, `<=`, `>`, `>=` or
`==` between sides that are an integer parameter, an integer field of the receiver or of a parameter (two deep,
`self.window.start`, or a bare field name in a method), the
`count()` of an array parameter or field, or a constant that is an integer or of an enum whose cases are integers (its raw
value; a character literal beside an integer is its code point), moved by a number, by a named constant (one at most),
by both or by nothing (anything else is `E3975`); a constant's value is read where the clause is proven, so the loop
invariant's form and this one take it alike:

```maxon
let tagBytes = 16

public function sealInPlace(mutates buffer ByteArray, from Count, until Count)
	requires from <= until
	requires until <= buffer.count() - tagBytes
end 'sealInPlace'
```

The declaration lowers the clauses into comparisons of the parameters (`ast.RequireTerm`, the entry's `preconditions`), which
callers in every module read as they read its signature: the clauses are part of the module's public text, so a change of
one recompiles the callers. The body knows them from its first statement on, as a condition that holds (`check.rangeCompareOffsets`). Every call proves each
comparison from what the analysis knows of its arguments where it is made, the receiver included, with the parameters
replaced by the arguments: a guard, a loop's invariant, the caller's own `requires`, a constant or an argument's span; one it
cannot prove is `E3976`, which names the comparison, its line, the function and what each parameter is at the call. A clause is
never evaluated: there is no check and no trap, and a function that states none costs a call nothing. A test, the
program's `main`, and each target or task of a project file are started with no written call (the one that `test` generates
is nobody's to change), so each comparison of their clauses is proven where it is written, from constants alone
(`check.rangeProveUncalledRequires`): `E3976` at the comparison, a test's by `check --tests` as by `test`
(`tests/servers/cli/test-refuses-a-clause-of-a-test-that-does-not-hold-at-the-clause.maxtest`,
`tests/errors/a-requires-line-of-main-that-does-not-hold-is-refused-where-it-is-written.maxon`,
`tests/servers/cli/check-refuses-a-clause-of-a-target-or-a-task-that-does-not-hold-at-the-clause.maxtest`). Every other
function that the compiler's code or the runtime calls with no written call meets a requirement or is a message, which
states no clause of its own. A recursive call proves
the clauses its body knows. An `async` call proves them where it is made, as its arguments are taken there. A call the code
makes with no call syntax proves them as a written one does: the `equals` or `compare` of a comparison on its left operand,
the `toString` of an interpolated value on the value, the `init` of `Type from` a literal, and a `for`'s calls of the
iteration protocol, `createIterator` on the collection before the loop and `current` and `advance` on the cursor at its top.
The cursor a `for` walks itself, or that the collection lends, is moved on by every pass, so nothing a test before the
loop learned of it proves a clause on it
(`tests/errors/a-for-that-does-not-prove-the-requires-lines-of-its-iteration-calls-is-refused.maxon`); the error names the
site, as "the call of 'current' this for makes at every pass". A clause that names a value the site supplies and no code names
is refused at the site (`E3978`), whatever the range analysis knows: a clause of `current` or `advance` on the cursor that
`createIterator` made for the `for`
(`tests/errors/a-for-whose-cursor-createIterator-makes-refuses-a-requires-line-of-current-or-advance-on-that-cursor.maxon`).
A clause of the same method called by name
names its receiver and is proven as any other. A call that leaves out an argument that a clause names does not prove the
clause, since the analysis does not follow the default into the declaration: `E3976` says to write the argument
(`tests/errors/a-call-that-leaves-out-an-argument-a-requires-line-names-does-not-prove-the-line.maxon`).

A requirement of an interface states its clauses at the end of its signature, and ties its key parameters to their tables from
its own parameters, as a function does ("Table keys"). A method that meets a requirement has exactly the requirement's
preconditions, stated and inferred: its body knows them and its callers, direct or through the interface, prove them. It states
no clause of its own (`E3977`) and no key of it is tied to anything that the requirement does not tie it to, whether its
type or an extension of its module says it implements the interface. So does a method that an extension of an interface
adds, where
that interface or one it extends requires it. A method that meets several requirements needs the same comparisons on each, in
any order, since a call through each interface proves that one's alone (`E3977`, at the conformance:
`tests/errors/a-method-that-meets-requirements-with-different-preconditions-is-refused.maxon`). A method whose preconditions
were published without the requirement, one of another module or one that an extension of an interface adds for a requirement
of another interface, needs the same comparisons as the requirement too. Two preconditions compare the values at the
same places of a call, the receiver or a parameter by its place and not its name, and the same constants. A method that
takes other parameters than a requirement of its name is given none of its preconditions, and meets it nowhere
(`E3016`). A call through the interface proves the requirement's preconditions whatever conformance
its value came by: through a value of the interface or of one that extends it, through a type parameter that the interface
bounds, by name or on `self` in a method an extension of the interface adds
(`tests/errors/a-call-through-a-type-parameter-that-does-not-prove-a-requires-line-is-refused.maxon`,
`tests/errors/a-key-tie-a-requirement-infers-is-proven-at-each-call-through-its-interface.maxon`). A message
of a service that meets a requirement, of an interface that requires service or not, has its preconditions too, and they are proven
wherever the message's arguments are fixed: at every send, direct or through the interface's handle, awaited or `async`, and
at every case of the service's message union, `T.Message.k(args)`, whose arguments a later post delivers; the error at a case
names "this case of the message 'k'"
(`tests/errors/a-send-or-a-case-of-a-message-union-that-does-not-prove-a-message-s-inherited-requires-line-is-refused.maxon`,
`tests/run/a-message-s-inherited-requires-lines-are-proved-at-each-send-and-at-each-case-of-its-message-union.maxon`). A
message states no clauses of its own (`E3978`): test the condition in the message and throw, or state it on a method the
message calls. What a case proved holds until the message is delivered, so a match on a kept message binds no payload
`mutates` that a comparison of the message's precondition reads, a clause's or a key's tie, the parameter itself, a field of it
or its count (`E3978`,
`tests/errors/a-payload-that-a-message-s-clause-reads-is-not-bound-mutates.maxon`): the message is taken apart and made anew, where
the precondition is proved again. A payload that none reads is changed in place
(`tests/run/a-kept-message-is-changed-where-no-clause-reads-and-made-anew-where-one-does.maxon`).
A function with preconditions is not a function value (`E3978`), since nothing would prove them there
(`tests/run/a-function-s-requires-lines-are-proven-at-each-call-and-known-in-its-body.maxon`), and in the runtime it is none
whose code's address is taken and none that the compiler calls for an entry (docs/COMPILER.md, "The raw layer"). A `requires` inside a
body is a syntax error, but for a `while`'s invariant.

A count a test narrowed is what a call that reads it gives: after `if buffer.count() < 16 then return`, `buffer.count() - 16`
cannot fail, and `if length <= buffer.count() - 16` compiles after such a guard. What proves `until <= buffer.count() - n` is a
guard that compares the place with the count, `if until + n <= buffer.count()`, whose sum cannot fail where `until` has a bounded
type (a record's length) or is known below the count: it records how far the count lies above `until`, which is the line. So
does a guard that compares the difference of the two with a constant, `if buffer.count() - until >= n` where the subtraction
cannot fail, as `n <= buffer.count() - until`, `buffer.count() - until > n - 1` and the `else` of `buffer.count() - until < n` do.

A side that combines two places, a call other than `count()`, and a function with preconditions as a value are not proven (#442).

A divisor that is not 0 may still be -1, so a signed `a / b` needs `b > 0`, or `b != 0` and `b != -1`. Proven code is
faster than it was before checked arithmetic, when every operation was checked.

**Accumulators.** A `for i in a upto b` (or `to b`) loop runs at most `max(0, b.hi - a.lo)` times (one more for `to`),
by the spans of `a` and of `b` where the loop is entered: `b` is evaluated once. A mutable integer local that the body
changes only by `v = v + e`, `v = e + v` and `v = v - e` is an accumulator of the loop, and keeps a span at the top of the
loop: where it was on entry, widened by the trip count times the most that the statements, counted as often as they can
run in one iteration (a statement in an inner `for` runs as often as that loop's trips, and one in an inner `while` is not
bounded), add and subtract. That span holds everywhere in the loop and after it, so a sum of small values over a loop of a
guarded length needs no `try`, and an operation is judged against it too, which is how a sum that fits only because the
loop is short is proven. Any other write to the local in the body (another assignment, a call that takes it as `mutates`,
its declaration in the body), and a `when` in the body, make it an ordinary variable again, and so does a bound
that is not smaller than the type's. A [bit pattern](#bit-patterns) wraps, so it is an accumulator only where that span lies inside its width
(`mayWrapIn`): `at = at - 1` three times from 3 keeps `0 to 3`, and from 2 it may be any pattern. What `e` adds is found by a probe, a walk of the body from the state that forgetting
gives, which records no error and no `Fails` and leaves no state behind; only a loop that contains such a statement, and
that is not inside a probe, is probed, so the cost is at most one extra walk of each loop's body per loop around it. A
`while` loop has no such bound, and neither has a loop whose `e` names the accumulator itself, since `v = v + v` has no
span that a count of runs decides.

### Ownership

The rules of [owned values](regions.md#owned-values), checked in one pass over each function after typing
(`maxon-bin/check/ownership*.maxon`, with places in `paths.maxon` and `parts.maxon`). A value of a record, union, `String` or
type-parameter type has one owner; every other access is a borrow that cannot outlive the call or match that made it.

- **Moves.** Binding a place (`let b = a`), assigning it, passing it to a `consumes` parameter, returning it, and
  storing it in a field or a union payload move it, and so does a conditional or a `match` arm that gives it. Using
  it afterwards is `E3102`, said once of each move, at the first use the check meets, as maxon reports one read of each
  (`Ownership.movesSaid`): a use on another path, such as the way out of a loop that moved it in an earlier iteration,
  says nothing more; assigning the variable again gives it a value again. A `while` loop's condition runs at the top
  of every pass, where the loop's entry, the end of its body and each `continue` meet, so a move in it meets what an
  earlier pass, or an earlier run of the condition, moved, as a move in the body does; a body that leaves by `break` on
  every path runs it once. A scalar is copied and never
  moves, and a fresh value (a call, a literal) needs no move. A conditional's or a match's value is always a fresh
  one, so a place in a branch is moved even where the whole expression is only borrowed, except where a function that
  returns a borrowed place returns the conditional or the match: that `return` is one of each branch (below).
- **Moving fields out.** A field of an owned value (a local, a `consumes` parameter, `consumes self`, or `self` in a
  destructor) is moved out like a whole one, at any depth through fields (`a.b.c`). The local is then partly moved: a fact
  about it lists the fields that are gone. Using it as a whole, and moving or reading a field that overlaps a gone one,
  is `E3102`; its other fields are still read and moved. Assigning a gone field gives it a value again (nothing is
  dropped, because nothing is there), and the local is whole again when none is gone. At the end of the local, the
  fields that are left are dropped, so each must be `Droppable`. Where two paths meet, a local is gone on the union of
  what either path lost, and a part that one path lost and the other still holds must be droppable, else `E3919`.
  Lowering moves the field with `moveat` on its address, which leaves 0 there; every drop routine skips an empty field,
  so the drop at the end of the local needs no knowledge of the path taken. A type with destructors is taken apart only
  inside its own destructors, at every record along the path, so `let note = t.note` cannot end a `Txn` without
  committing it (`E3922`; also for `match consumes`).
- **Destructors.** A type that declares one (`function commit(destructs self)`) cannot be dropped, so a value of it is ended
  by calling a destructor, which moves the receiver in, or moved on; ending a scope, overwriting it or discarding it
  without either is `E3919` (see "Generics": Copyable and Droppable).
- **`x.clone()`** is a deep copy that every type has, so no type may declare a method `clone`. It allocates a new
  box for each record inside `x`, and each union held in a box, and a new string for each string, so that every value has an owner of its
  own to free it. A value whose type is not `Copyable` has no `clone()` (`E3918`).
-  **Conventions.** A parameter takes its argument as `let` (no marker: an immutable borrow), `mutates` (a mutable
  borrow; the caller sees the change and passes no marker) or `consumes` (the callee owns it). The marker comes before the
  name (`consumes item T`). A method's receiver is `self` (let), `mutates
  self`, `consumes self` or `destructs self`. A `consumes` parameter is owned but not mutable, like a `let` local: move it into a `var` to
  change it. Assignment, and passing as `mutates`, need a mutable place: a `var`, a `mutates` parameter, or
  `mutates self`, through fields that are all `var` (`E2013`). `self` itself is the receiver and not a place that can be
  replaced, so it is never a `mutates` argument (`E2013`); a field of it can be, and a method can be called on it.
-  **Borrows are second-class.** A `let` or `mutates` parameter, a `match` binding of a payload that is not a
  scalar, and anything reached through one is borrowed: moving it anywhere (a binding, a field, a `consumes` argument,
  the return value) is `E3900`. An element of a collection, which the collection owns, and a part of a frozen value or
  of a temporary, which is dropped when its statement ends, are not moved out either (`E3901`); `clone()` is the fix for
  all of them. A read of an element, `get`, `first`, `last` and a cursor's `peek`, lends it where it is,
  since the collection still owns it: a copy is explicit, `.clone()`, and a value that owns nothing is read as a value
  (`total + try a.get(i)`), so the element needs no `Copyable`. A match binding with no `mutates`
  also cannot be assigned, and the subject cannot be assigned, moved or passed `mutates` while the arm runs (`E3186`). There are no
  local projection bindings (`mutates r = a.f`): borrows exist only as parameters, match bindings, call arguments, the
  results of functions that return a borrowed place, and a `let` bound to one (below).
- **A match arm can lend a payload to change.** `port(mutates p)` binds the payload where it lies in the subject, so
  `p.wait()` changes it there and `p = v` writes it, a scalar payload too. The subject is a place the function may change
  (`E2013`) and is not used in that arm, read or written (`E3186`), though a field beside it is, assigned as well as read
  (`self.k = p.waits` in a match on `self.link`); `p` is not moved out, though `exchange` swaps it.
  `self` may be the subject in a `mutates self` method, and the change reaches the caller's value whichever way the union
  is held, through an interface value too: a `mutates self` method of a union held as one value, or of a String, takes
  `self` by address.
- **A function can return a borrowed place.** `typeEntry(tt TypeSlot, reads TypeTable, t TypeID) returns borrowed
  TypeEntry` gives a place of type `TypeEntry` that it borrows from its arguments, where `returns TypeEntry` gives a
  value the caller owns. `borrowed` is a word only between `returns` and a type, so it stays a name everywhere else.
  Every `return` of such a function names a place in what the caller lent it: a `let` or `mutates` parameter or a `self`
  that is not `consumes`, a field or an element of one at any depth, or a call of another such function whose lenders,
  those it may return a place of, are such places (a scalar argument lends nothing to a place that is not a scalar, and
  a place lent from a view or a cursor, which holds a borrow and owns nothing, lies in what it borrows, which must then
  be such a place, but for a part of the value's own words, which must lie in such a place itself; a built-in's lend lies in its receiver alone, so its index lends nothing). The place may be a frozen value
  that holds a `T` (`frozen with T`, at any depth): the function returns its contents, a read-only place rooted where
  the frozen value lies, as a `let` parameter and a `let` receiver read the contents of a frozen value they are given
  (one rule: `check.lendsContents`, and `ir.contentsLent` in lowering, the word `rt.frozen.get` gives). A binding of a
  `match` that does not consume its subject owns nothing, it stands for a part of the subject, so it, a field of it or an
  element of it is returned exactly where a place of the subject could be, however deep the matches nest: `some(w) then
  return w.name` is legal where the subject is a field of `self` or a `let` or `mutates` parameter, and `E3926` where it is
  a local that owns its value. A `return` of a conditional or a `match` expression is a `return` of each of its branches,
  nested ones too (`ast.returnedForm`, which the law, the summary of what a result lies in and the lowering ask): `return
  a if c else b` is judged and lowered as two returns, a value made in a branch is `E3926` at that branch, and a branch
  that panics or throws gives nothing. Each branch is converted to the declared result by itself, and refused at the
  branch where it cannot be, so the branches need no common type. A conditional or a `match` inside a `try` that gives a
  value on a failure, as its operand or its fallback, is one value and no `return` of each branch (`E3926`): it is
  written outside the `try`, and each branch that can fail has a `try` of its own. One walk of the body is both the law of
  these rules and the summary of what a result lies in (`check.ReturnedWalk`), so what is accepted is what a call lends. A
  local is followed to what it stands for (`check.standingOf`): a `let` bound to a borrowed result to its initializer, a
  name that a `let` destructuring declares to its item of what is taken apart, the variable of a `for` to an element of
  what the loop walks, where the element lies there (an element that a cursor lends out of its own words, as a record in a
  field of the cursor is, lies in the cursor, and so ends with the loop where the loop makes the cursor), and a `var` bound to a borrowed result to its initializer and every
  value stored in it. A value that holds a borrow and owns nothing, a view, a cursor or a record of them, stands for what
  it borrows, so a place it lends is returned though a local holds it, unless the place is the value or a part of it
  (`check.lendsBorrowedAlone`, which a call's lend and an element of a loop both ask), or the result holds the value
  itself, as a tuple with a cursor in it does. Where the function lends no place to be changed, a result may be a value that is in no
  such place. A view is judged by what its words borrow, whatever made or holds it, unless a call lends it: one made of
  a parameter, held in a local or taken apart from a tuple is returned, and one that borrows from a local that owns what
  it holds is not. What an argument borrows is the caller's however its parameter takes it, and only the parameter's own
  place is the function's, so of a `consumes` or `destructs` parameter (`ast.ownsValue`) the function returns a view
  that the parameter is, or that a record or a tuple it takes holds, and what a call lends from such a view
  (`check.requireRootLent`). A place in the parameter is `E3926`, and so is a value of a type parameter's type, `Self`
  or an associated type that is returned as it was taken: in the body it is a place, since it may own what it holds, and
  the message says to declare `returns T`, which gives the value with what it borrows. Generic code that passes such a
  parameter on (`return self.taken()`) is accepted, and each call asks what its own argument borrows. A scalar is
  returned as its value, but by a method that lends by address (below). An interface result that the function puts in a
  box is judged as the value put in it, any scalar being accepted. Any other local is the function's own, as are the
  variable of a `for mutates`, a binding of `match consumes`, a value made in the function (a call's own result, a
  record, a String with parts) and the place of a `consumes` or `destructs` parameter, and so is every local in
  a method that lends a place to be changed, whose result is an address. A place in one is `E3926`, whose message says
  what to write; a view among the items of a tuple
  that borrows from one is `E3927`, and a place in a `lazy` parameter is `E3986`. A `mutates self` method lends through a binding
  only where the binding is written `mutates`, and lends what lies behind the payload, a field or an element of it; the
  payload itself only where its type names no type parameter and is held in place (`E3926`: a union may hold any other
  payload in a form with no place of the payload's type, a tagged word or a niche). A miss inside, such as an index out of
  range, traps as it does anywhere. It may be a
  method, generic, exported and called from another module, and added by an extension. It may be the `current()` of a for,
  which lends each element to the variable (see "Primitives"). It may throw: a failure leaves before any place is lent,
  since the lend is the `return` and nothing runs after it, so a `try` around the call gives the place only where it is
  lent (a `try` block, an argument, propagation, a handler that leaves, `otherwise panic(...)`), and a scalar read out of
  it takes a value fallback (`try p.counter() otherwise 0`). The checker refuses it as a function value, since a function
  type and a closure have no syntax for a borrowed result (`E9000`: pass a closure that clones the place), and as the
  `init` of `Type from "text"`, which takes a value of its own from what it calls (`E9000`: declare it `returns T`).
- **A requirement can lend a place.** `function label() returns borrowed String` in an interface is met by a method that
  lends one, and by one that gives a value only where the requirement's receiver is `let` and the value is a scalar that
  is not a float, the one kind whose borrow and value are the same word (`check.borrowIsValue`; `E3016` for any other: a call
  through the requirement would own nothing it could drop, and a view, which is no scalar, is written to an area it does not
  give). A `mutates self` requirement lends a place in `self` to be changed: a call through it is held to the signature alone
  (`ast.declaresLendToChange`). A value has no such place, so only a method that lends one meets it; declare the method
  `returns borrowed`, or the requirement without `borrowed`. A `mutates self` method whose body lends only to be read (below)
  does not meet it either, which is `E3016` at the conformance, once the bodies are checked
  (`check.verifyLendRequirements`). A call through it, on a value of a type parameter or of the interface, is a
  projection as a direct call is (`check.requirementCall` gives every such call the requirement's result), so it borrows
  the receiver and the lent arguments for as long as the caller uses the place. A send of it through an interface's handle
  lends nothing: the reply is a value of the sender's own (see "Interface handles"). A requirement that lends may throw, as a
  function may.
- **Its call is a projection**, under the rules of an element (see "Primitives"), through one notion of a place in
  the checker (`projectionOf` and `lentPaths`, `maxon-bin/check/paths.maxon`) and in lowering (`ast.isStorage`): read, the
  result is a `let` borrow, a base of a field, a method with a `let` receiver, and an argument to a `let`
  parameter; binding it, returning it from an ordinary function or passing it to `consumes` is `E3901`, or `E3900` where
  what it borrows from is borrowed itself, and `clone()` is the fix; a scalar result is copied like any scalar.
  Assigning through it, passing it to `mutates`, calling a `mutates self` method on it and moving it on as a for's cursor
  are `E2013` in this form, which lends a place only to be read. The place lies in what is passed at the positions,
  `self` among them, that some `return` of the callee may give a place of, which the callee's module proves from its
  body and publishes with the function's other facts (`ast.lendsFrom`, `check/lentplaces.maxon`). So the result borrows,
  for as long as the caller uses it, those of the arguments given to its `let` and `mutates` parameters, the receiver
  among them, and what those given to its `consumes` and `destructs` parameters themselves borrow, where their type holds
  a borrow (`check.lendsFor`). The proof names positions and no type, so every instance of a generic function reads the
  same ones, and each call asks its own arguments' types.
  Where no body decides (a call through a bound or an interface value) or the proof cannot follow a `return`, it borrows
  each of them, as a
  `let` projection in Hylo borrows its `let` arguments. The body decides for what `returns borrowed` gives alone, a place or a
  view: a value that holds a borrow and is given without it, an error, what a call may store in a `mutates` argument and what the coroutine of an `async` call holds are
  judged by the signature. Everywhere a place is held (an argument while later ones are evaluated, an operand, a for
  over it, a match binding of it) the result holds each of those, and an argument passed `mutates` or `consumes`
  beside it that overlaps one is `E3186`. A built-in that lends borrows its receiver alone, so `v.get(i)` of a view
  borrows nothing of `i`. A scalar
  argument lends nothing to a result that is not a scalar. A view or a cursor is no scalar: it lends, and a result lent
  from it lies in what it borrows (`check.standsForBorrows`), but for a part that lies in the value's own words
  (`ast.placeLiesWithin`), as a record in a record does, or one given at its address, which lies in the argument. An
  argument that the callee takes over ends with the call, so it stands for what it borrows alone. A view so lent, or
  given at its address and then returned, is a copy of its words, which lie in no argument. A managed result then holds
  what it borrows, so `firstOf(names.slice(0, endIndex: 1))` holds `names` and a change of `names` while the result is
  used is `E3186`, and a scalar is read as a value and holds nothing after the read. A
  value that holds a borrow, made in the statement and held there (an argument while later ones are evaluated), holds what
  it borrows the same way.
- **A lending method lends with the access its caller has to the receiver**, as Hylo's subscript has a `let` and an
  `inout` accessor, here one body. A method with a `let` receiver whose every returned place lies in `self`, a field of it
  at any depth or what another such call gives of one, which the checker proves from the body (`check.lendsInSelf`, kept in
  the module's typing), lends that place at its address (`ast.lendsByAddress`, the one function that lowering, the
  interpreter and the tables of interface values ask). What another call gives is decided once every body of the module
  is typed, in the verify (`check.decideLenders`), as the greatest set that holds, so the order of the declarations and of
  the modules changes nothing: a call that goes round a cycle of methods gives a place that another of their returns gives,
  so it decides nothing. Every method of a cycle lends by address where the other returns of its methods do; methods that
  lend only through one another lend nothing. A method with an error in it is taken to lend, so that no
  write through it is refused for that error alone. Each such place must also be of the declared result's type, held
  alike and with the same range, as a `mutates` argument is (`check.writableAs`: a typealias is its own type, and two
  function types of one shape are one place), or be re-branded as it by a cast (`ast.rebrandsPlace`); a cast of a number
  or of a function is a value. A method that returns a place of another type, an int field as a float, a
  packed byte as a wider int, a range or a subtype as another alias, lends the value that the return converts, read-only:
  writing through it is `E2013`. A method that reaches a place through a `let` field on any `return` lends what it returns
  only to be read, on whatever receiver: a change through it is `E2013`. Called on a receiver the caller may change (a
  `var`, a `mutates` parameter, a writable part of either, a place lent to be changed), the place may be assigned through
  and passed `mutates`, and the receiver is held for as long as the place is used, as any change holds it
  (`check.lendsWritably`).
  Such a change is a change of a part of the receiver that the caller does not know, through every lend of a chain
  (`check.requireLentReceiverChangeable`): while a `let` or a `var` bound to what the receiver lends is still used, or a
  `for`, a `match`, an argument, an operand, a part of a string, the target of an assignment or a value that holds a
  borrow holds the receiver, it is `E3186`; while a coroutine has the receiver it is `E3943` or `E3102`; in the argument
  of a lazy parameter it is `E3983`; and a closure that reads the receiver allows it, as it allows a change of its parts.
  A `for mutates` may walk an array so lent (see "Iteration"). Where what the chain lends from is a capture of a closure
  or a place from around a parallel loop, a change through the lend that may not be made is refused as a change of that
  place itself is (`E3210`, `E2013`, `E3962`);
  called on a receiver the caller may only read (a `let`, a `let` parameter, a `let` receiver), the place is read-only
  and the receiver is shared, so several such reads may be live at once. The others stay read-only and give the value
  where they lend: a method whose receiver is passed in registers (a scalar, a String: what it lends is a copy, and a
  change through it is `E2013`, saying so), a place reached through a `let` field, the contents of a frozen value, a place in a
  parameter, a String that lies in no place of `self` (a literal, a slice), a tuple written in a `return` (see "Tuples"), and
  a built-in that lends a view. A String field is lent at its address as any other field is, in a record that is generic and in one
  that is not, and so is a union held as two words. A frozen value in a `var` field is a place too: it is replaced whole
  through a lend, and what lies inside it is never changed. A read through the address is the load the value's read was, which
  takes the field's offset into its own address (`x64.rules`). What a change selects from a place that a call lends is judged as the same selection from a variable
  is: through a `let` field it is `E2013`, and in a frozen value's contents `E3197`, a payload of one bound `mutates` among
  them, whatever the lend allows, and the
  same holds where a further call of a chain takes such a selection as its receiver.
  A conformance, of the type's declaration or of an extension in any module, changes nothing of how the method lends: a
  call through a type parameter loads the value at the address where the requirement gives the value, and an interface
  value's table holds a stub that does (`ast.loadStub`).
- **A `mutates self` method whose every `return` gives a place in `self` lends it to be changed** (`ast.lendsToChange`), as
  Hylo's `inout` accessor does: `function
  first(mutates self) returns borrowed Cell` gives a place that the caller assigns through (`p.first().n = 10`), passes to
  a `mutates` parameter (`bump(p.first().n)`), calls a `mutates self` method on, and reads as the form above lets it. The
  place lies in `self` alone (`check.requireLentToChange`): a place reached through a `let`
  field, the contents of a frozen value and a place that another method lends only to be read are `E3926`, while a lend of
  a place that another such method lends is one (`h.inner().first().n = 7`), and so is an element of a
  collection that lies in `self` (`self.cells.get(0)`). A `let` field or frozen contents selected from a place that
  another method lends are refused the same way. A place lent to be changed is changed at its address, so a cast of a
  function value, a copy of a reference, and a try that gives a value on a failure, both from `self`, are none (`E3926`), returned alone or
  by a branch of a conditional or a `match`; a try that leaves on a failure gives the place it lends. The place is of the declared result's type, held alike and with its range
  (`check.writableAs`, `check.requireLentAsDeclared`): one that the return would convert, or a subtype's that it would
  widen, is `E3926`, which names both types, and the fix is to declare the result with the place's type. A tuple that
  lies in `self` is lent to be changed as any other value is, and so is one that an instance of generic code makes of a `T`
  or of an associated type. A tuple written in a `return` (`return (name, count)`) is a box of borrows made in the method,
  which has no place that a change could reach, so it is `E3926`, alone or in a branch: return a tuple of `self`, lend each
  item from a method of its own, or take `self` as a `let` to lend the tuple to be read. The call passes its
  receiver `mutates`, so the receiver must be a variable that may change, and the place holds the receiver, and nothing
  else, as long as the caller uses it: changing the receiver while an assignment's value or a later argument is computed,
  and two places it lends passed `mutates` to one call, are `E3186`. The callee returns the address of the place's word,
  whatever the place holds, a String or a float included; a read loads the value from it, and a change writes through it.
  A record held in place is the address of its words already, which the callee returns, and the caller's place of it is
  a word of its own that holds that address, as every place of a value held in place is. Such a record may lend `self`
  itself (`return self`), and the caller changes or replaces it where it stands. Any other receiver is passed as its
  value, with no place of the caller's behind it, and lending it to be changed is not supported (`E9000`, at the
  return): `check` reports it for a type that is not generic, and a build for each instance of a generic type that is not
  held in place.
- **A `mutates self` method that gives, on some `return`, what does not lie in `self` lends only to be read**, on every
  `return`, as a method with a `let` receiver that reaches a `let` field on one does. `mutates self` says that the call
  changes the receiver, and the body says what it lends: `function choose(mutates self, items Array with T) uses T returns
  borrowed T` draws from `self` and gives an element of `items`. Such a `return` gives a place in another parameter, whatever its
  convention, or a value that lies in nothing and that a method lending to be read may give: a String literal or a
  scalar's value, a cast of a number among them, and one that a method lending so gives. What the compiler cannot follow to
  `self`, as what a caught error or a promise in a local borrows, counts as outside it. The method is then under the laws of the first form: a `let` field, frozen
  contents, a converted place and a tuple written in a `return` are lent to be read, each value is given where it lends, and
  a change through the lend is `E2013`. The result borrows what the returns lie in (`ast.lendsFrom`), and the receiver only
  where one of them lies in `self`: `choose` may be called again while an element that it gave is used, and a change of
  `items` meanwhile is `E3186`. The checker decides it of the module's methods together (`check.decideReading`), before the
  passes that follow values, since one may give what another lends: a call of a method that is not found to lend to be read
  says where its place lies alone, and each one found has the rest followed again until nothing more is found, so the order of
  the declarations and a cycle of calls change nothing. A method whose body holds an error, and one that returns what such a
  method lends and is not found to lend to be read, are taken to lend by address and borrow nothing for what is not known
  (`check.assumeUnjudged`), so no call of them, no change through them and no conformance is refused for that error. A method whose
  every `return` lies in `self` gives nothing that a method lending to be read lends (`E3926`). It publishes with the module's facts the positions of each method that lends to be read, whatever they
  are, and of none that lends to be changed (`ast.CallFacts.lentFrom`), so a body that starts or stops lending so has the
  modules that call it checked and lowered again.
- **A place that a call lends by address is as wide as its type**: 1, 2, 4 or 8 bytes for a number, a `bool` or an enum. A
  field or an element is lent as its own address, wherever it lies, and the callee reads and writes those bytes alone: no
  neighbour is touched, and nothing is copied back over one. A local that a register holds is written first to a slot of its
  width, which stands for it for as long as it is lent and is read back where the call returns or throws. Every target is
  little-endian, and a failed checked assignment through such a place leaves the value that was there.
- **A `let` bound to a borrowed result borrows it** (`check.bindsLent`): `let t = s.trim()` or `let e = entryOf(table)`
  binds the place, or the view (see "Text"), with no copy, and owns nothing, so nothing drops at its end. It is read as a
  `let` parameter is: moving it anywhere is `E3900`, whose fix is `.clone()`. Until
  its last use it holds what the call lends from, as a lend in Hylo ends at its last use: changing or moving that makes
  the `let` stale, and the change is `E3186` only where the `let` is read again on some path, a later iteration of a loop
  among them ("which is still used at line N", or "used again in the next iteration"), whose fix copies what the `let` is
  bound to; binding it again (the next pass of a loop) ends that. The change is refused at once where the `let` is still
  held: passed to the call that makes the change, captured by a closure or held by a value that holds a borrow that lives,
  lent to an `async` call's coroutine until its await, or the subject, the collection or an operand of the code around the
  change. The rule is the moved-value facts' (`OwnFactKind.factLentChanged`, `check.requireNotProjected`, `applyStale`,
  `readRoot`), so nothing is computed but where a lender changes, and nothing changes at run time. The change that a `for`
  makes of what it walks (`check.OwnWalk`) is applied where the lowering makes it: a factory's before the loop, `current`'s
  and a drain's at the loop's head, on entry and after each back edge, and `advance`'s at the end of the body and at each
  `continue`. A loop that ends by itself ends where `advance` failed, ahead of the next `current`. A `for mutates` or a
  parallel loop changes an element where the body changes the variable, through the array that the variable's element
  lies in, and what an iteration of a parallel loop leaves stale is stale at the top of every iteration. A move into an
  argument waits for its call as any change does, and one into a part of a literal, a record, a tuple, a union case, a list
  or a map, waits for the literal, and then for the call or the literal that takes that one; no other part may hold what the
  value lent (`check.endLiteral`). An exit that drops the value in flight before then leaves what it
  lent stale where it goes (`check.withFlightEnded`), and one that moved into a temporary, as in `(w, 5).1`, ends with the
  branch, the arm, the operand of an `and` or the side of a `try` that drops the temporary, whose value may not hold what
  that lent (`check.endTemporaries`). A move that no call and no literal waits for takes effect at once (`check.moveMade`),
  and the subject of a `match consumes` is taken before its arms. Each
  place lent must outlive the statement: one made there, such as `name().trim()`, is `E3927`, fixed the same way; a literal and a constant outlive it. A result lent from such a `let` lies in what the `let` holds, so it holds
  that in its place (`check.boundPaths`).
- **A try over a call that lends a place (a managed one or a view, `ast.lendsPlace`), with a value on a failure, lends one
  or the other** (`ast.isLentTry`):
  `let name = try shelf.name(i) otherwise "none"` binds a borrow of the element on a success and of the fallback on a
  failure, and copies neither. The borrow, and one of a field of what the try gives, holds what either may lend from, the
  call's lenders and the fallback's (a place it names, a place a lent try it falls back to lends, or the local below with
  what the value in it borrows), so changing either meanwhile is `E3186` (`check.addLentPaths`, through
  `check.placeBases`), and a function that returns it, or a field of it, returns both, so a fallback in a local of its own
  is `E3926`. A value that holds a borrow of it, such as a slice of what it gives, is `E3927` where it outlives the
  statement (bound, kept in a record, or given to an `async` call) and the place or the fallback lies in a value the
  statement makes and drops (`check.temporaryIn`). A binding to a borrowed result keeps instead each value its statement
  makes that it lends from through a fallback, and each constant read there that is built where it is read, no datum of
  the executable (`check.keepValue`, `ast.keptValue`): the value lives until the binding's block ends or, for a `var`,
  until the statement runs again and has made its new value. Every way out of that block ends it, an exit written above the
  statement that a later pass of a loop takes included (`ir.KeptGroup`). A var bound to a borrowed result that is declared in that
  block or inside it may be given a place in the value (`check.madeWithin`), and the statement's next run ends it there
  (`check.endKept`), so a use after that is `E3186`; one declared outside the block, which outlives the value, is `E3927`,
  and so is the statement's new value where it may lie in the value the run before kept, through what holds it (the var
  itself passed to a call that may return it). Only the value itself is kept: where it borrows what ends with the statement,
  as a cursor of an array made there does, the binding is `E3927`. Where a cast or a conditional of function values takes
  the value over and gives it on, as in `lend(make() as Reader if c else other)`, what it gives is the value kept
  (`check.PlaceBase`). A fallback that is a value made there, such as
  `"#{i}"`, a call's result or a `try` that lends no place, moves into a local of the enclosing block that the checker declares for it (`check.holdFallback`,
  `ast.fallbackHold`), which is filled only on a failure and dropped where the block ends. An arm of a `match consumes` is
  such a block, and so is the condition of an `if` or a `while`, whose fallback is dropped where that evaluation of the
  condition ends. Nothing can end the value in that local, so the fallback must be `Droppable` (`E3919`, and `E3213` for a
  promise). One made in the argument of a kept `async` call belongs to the coroutine instead (see "Coroutines"). A String literal with no parts is static and needs none. Either is lent only to be read: assigning through it or passing it `mutates` is `E2013`,
  and a change in place goes in a try that leaves on a failure, as a try block does. Moving it out is `E3900`/`E3901`, whose
  fix copies the whole try, `(try ... otherwise "none").clone()`; a scalar read out is a value, as it is from any place.
- **A `var` bound to a borrowed result is a view** (`ast.LocalEntry.isView`): it borrows as such a `let` does, owns nothing
  and holds what its binding lends from until its last use, as such a `let` does, and it may be assigned another borrowed result that lends only
  from within what it holds, from itself, or from what the assignment keeps (above), as a parser narrows what is left to read with `rest = rest.sliceBytes(n,
  endPos: rest.byteLength())`: no copy, no allocation, and nothing drops. A result lent from another place, which the
  `var` could outlive, is `E3927`, any other value, which would need an owner, is `E3901`, and changing it in place
  (passing it `mutates`) is `E2013`; each is fixed by binding the `var` to a copy, `.clone()`, which owns its
  value. The rule is local to the function, as a re-borrow of the same place in Rust is; a projection in Hylo is never
  rebound (assigning a `let` projection is an error and assigning an `inout` one writes through it), so a `var` view
  follows Hylo in everything but that it may be rebound.
- **Exclusivity.** A place is a local or parameter followed by field selections and element selections (what `a.get(i)`
  lends, see "Primitives"), and two places overlap when one is a prefix of the other (`a` and `a.f`; `a.f` and `a.g` do
  not; two elements of `a` do, for every index; the variable of a `for mutates` is an element of the array it walks,
  see "Iteration"; a `mutates` match binding is a payload of its subject, apart from the others of its case). An argument passed `mutates` or `consumes`
  must not overlap any other argument of the call, receiver included (`E3186`). The rule applies to every
  argument that names a place, scalars too, except that a value a `consumes` parameter copies (a scalar or a frozen
  value) is read there as a `let` argument is, so `m.upsert(i, value: i)` is fine, and a value that owns nothing (a
  scalar) read for a `let` or `consumes` parameter, from a variable, a field, an element or what a lending call lends, is
  copied into the call before it runs: it may go beside an argument passed `mutates` that holds it, so `b.assign(b.v)`,
  `a.push(try a.get(0) otherwise 0)` and `try a.set(0, value: try a.get(1) otherwise 0)` are fine for integers, and only
  beside its own place passed `mutates` (`raise(n, by: n)`) is it refused, as maxon decides both (`CallAccess.copiedOutOf`).
  Whatever a C function is lent is copied into the call before C starts (`ast.isReadBeforeCall`), so it may overlap the
  foreign value that the call is made on, `c.puts(c.app.title)`, named there, by a `let` that nothing reads later or by a method
  that lends it from the value as a parameter that it only reads (`c.puts(p.titleOf(c))`), and nothing else that C writes. That value may be an element or a lend as well as a variable or a field, and what evaluating it
  changes is changed before the arguments are read, so a `let` lent from what a `mutates self` lend is called on is stale by
  then. This is of a call that names the C function, with `async` too, never of a Maxon function, a requirement or a function
  value.
  A scalar that a method lends to be changed stands for every scalar place of its receiver, since which one it is lies in
  the method's body. A scalar read out of the same receiver beside it is refused as its own place is (`E3186`); pass a copy
  (`.clone()`) or a local.
  An argument that is a borrowed place stays borrowed while the later
  arguments are evaluated, and so does the target of an assignment while its value is, so a call nested there that
  changes an overlapping place is refused too (`E3186`), except for two holds that a change leaves where they are:
  `self` whole held as an argument (`self.captureOf(try self.stop())`), never a place lent from it, which the change may
  replace (`self.show(self.firstName(), n: self.stop())` is refused), and a field `self.f` held as the target of an
  assignment (`self.f = try self.stop()`), where `stop` mutates `self`. No method replaces a record that is `self`, nor an
  array that never grows (a `FixedArray`, a `SideTable`): it is never assigned, and is passed `mutates` only as a receiver,
  so its box and its field's slot stay put, and the read or the store after the call sees what the call left, as maxon's
  order has it; a move out of either is still refused (`check.keepsItsPlace`, and the interpreter's windows leave out the
  `self` that the running code names, a method's receiver or what a closure's body captured of it). A method may replace what a union's `self` holds, through a payload its match binds with
  `mutates`, a String's is taken as one it may, and the first growth of an empty `Array` or `Table` puts a new box in its
  place (`ast.selfBoxMayMove`), so the first hold leaves such a `self` alone only as the receiver of a `mutates self` method,
  and an `extension` of an interface, whose `self` may be any of them, is held to the same (`check.methodsReplaceSelf`). A
  closure that reads an array's `self` holds its place, so the array's `self` may change while the closure lives. An operand is evaluated to a value before a later operand's
  `mutates` access begins, left to right, so an operand that only reads the place first, `sum(s.byteLength(), b: put(s))`
  or `f(s.clone(), n: put(s))`, sees it as it was and is not refused (see "Where it differs from Maxon" in DIFFERENCES.md).
- **Initialisation.** `var x as T` declares a variable with no value. Reading it before every path has assigned
  it is `E3902`.

### Borrowing values

A cursor of a raw buffer, `__ManagedMemoryCursor with T` (see "Primitives"), points into the buffer it was made from: it
borrows it. So does a String's, `__StringCursor` (the String's two words and the byte positions of a grapheme cluster,
made by `create(text)`), whose `current()` lends a cluster's view, and `advance()` moves on; the library's `StringIterator`
holds one as `ArrayIterator` and `ListIterator` hold a buffer's. So does a view of an array, `ArrayView with T`,
which owns nothing (see "Primitives"). So
does every value of a type that holds one: a record with a field of such a type, a union with such a payload,
a tuple or a collection of such elements. Holding a borrow is a property of the type, structural as `Copyable` and
`Droppable` are (`check.holdsBorrow`), as Swift's non-escapable types and Hylo's remote parts are, and it is checked in the
ownership pass (`maxon-bin/check/ownership_borrows.maxon`), so a correct program pays nothing at run time: a cursor is the buffer
and an index, and nothing counts references.

- **What a value borrows.** A call that gives one borrows each managed place it is lent (`let` or `mutates`, the receiver
  among them), as `names.managed.createCursor()` borrows `names`, and carries what each argument that holds a borrow
  borrows, the default of an argument it leaves out among them. A call of a function that `returns borrowed` lends the value,
  which borrows of those arguments the ones alone that some `return` may give a place of (`check.resultLenders`,
  `ast.lendsFrom`), and of a method that lends to be changed the receiver alone: what the call stores in an argument, that
  argument borrows already. So a `var` that a call gives a view takes no view later of an argument that no `return` gives
  (`E3927`). A record literal carries what its fields borrow, the default
  of one it leaves out among them. `createIterator()` and `cursor()` return one as a function
  that `returns borrowed` returns a place, with no word for it in the signature. A union case with no payload borrows
  nothing, though another case of its union holds a borrow.
- **A value that owns storage beside what it borrows lends its own place too** (`ast.ownsLendable`): a record, a tuple or
  a union with a view or a cursor among its parts and an array, a String or a record among them as well, and a collection
  of values that hold borrows. What is made from it may lie in either, so it does not outlive the value (`E3927`), which
  is not changed while the result lives (`E3186`). A cursor, a view and a value made of them and of scalars own none, an
  iterator of the library among them, so a cursor may be advanced while a view it gave is alive.
- **A function value lends its call**, as a receiver does: what the call gives, or writes to a `mutates` argument, borrows
  the place of the function value, whose closure may hold what it gives, and carries what the closure itself borrows. So
  the result does not outlive the function value (`E3927`), which is not changed while the result lives (`E3186`), nor
  while a coroutine reads it (`E3943`), by an assignment or by another call of one that mutates its captures, by its name, a
  field or an element, or by `async`. A function value made in the statement, as in
  `make()()`, is a temporary. One whose closure owns nothing a result could point into lends nothing: a named function, a
  function value of a module-level or `static let`, a closure that captured nothing but copies of scalars, and a `let`
  bound to one of these. It is judged by the value, never by its type, so a function value in a field, an element or a
  `var` lends whatever it holds. A cast and a conditional of function values lend what their operands do; of a type that
  mutates its captures they take the value over, and give one of their own.
- **A value no variable names holds its borrows while it is used.** A `for` over a value that holds a borrow and lies in
  no variable, as `for x in walkOf(items)`, holds what it borrows for the whole walk, so changing `items` in the body is
  `E3186`; a temporary of the `for` lasts as long as the walk. A match that gives a value borrows what the value of each
  arm does, a payload that an arm binds standing for what the subject holds. A value computed in a scope of its own, a
  branch of a conditional, an arm of a match, either side of a `try` that gives a value or the argument of a lazy
  parameter, ends what it makes there, so it borrows none of it (`E3927`). So does the fallback of a try that lends a
  place; the place it lends on a success may lie in a value the statement makes.
- **Where it may go.** It is bound to a local with `let` or `var`, which holds each place it borrows for the local's scope:
  changing or moving one there is `E3186`. It is passed to any parameter, which lends it or hands it on to what the call
  gives. It is returned only where everything it borrows is lent by the caller: a `let` or `mutates` parameter or `self`,
  or what a parameter of a type that holds a borrow carries, a `consumes` one among them (`E3927` otherwise, for a local
  or for the place of a `consumes` or `destructs` parameter). A name that stands for something else is judged there by
  what that borrows: a binding of a `match` that does not consume its subject by the subject, the variable of a `for` by
  what it walks, and a `let` bound to a borrowed
  result by what lends it. It is assigned to a variable or a field, or passed to a call beside a `mutates` argument of a
  type that holds a borrow, only where that place borrows the same already (a `var` declared with no value borrows nothing yet), or is a parameter and it borrows only what the caller lends
  (`E3927`). What is read through a `let` or a `var` bound to a borrowed result borrows that name, not what lends it, so it is
  stored only where the name is borrowed already. A `var` bound to a borrowed result owns nothing, so the places it holds
  decide alone what it is given, whether or not its type holds a borrow (see "Ownership", `check.viewAssignOwn`). A variable that a closure captured may outlive everything else the closure sees, its parameters and other
  captures among it, so the closure gives it only what the variable carries already. No variable, parameter, `self` or
  capture is given a value that borrows its own place, since a change of it would free what the value points into
  (`E3927`); it may be given what it carries, as `p.rest = p.rest.slice(..)` does where `rest` is a view.
- **An error borrows what a result of its call would** (`check.errorBorrows`): a call that fails gives its error in place
  of its result, so where the error's type holds a borrow it borrows what every lender of the call lends, whatever the
  function puts in the error, and a `throw` what the thrown value borrows. A `throw` goes to the `try` that takes it, as
  a call's failure does, and is judged there.
  The name a handler binds the error to holds those borrows while the handler runs (`E3186` for a change of what it
  borrows there). The handler runs once what is declared inside the `try` has ended, so an error that borrows one of those
  is `E3927` where the handler names it, and so is one passed on to the caller that borrows anything the caller did not
  lend. A fallback that the `try` makes (above) lives while the handler runs where the block that holds it was open before
  the `try` began, as for `if (try f(try a.get(i) otherwise make()) otherwise (e) 'h' .. end 'h')`, and has ended where the
  block lies inside the `try`, as a handler's block or an arm of a `match consumes` does (`check.endsBeforeHandler`, over
  the scopes that lowering opens, which `check.enterScope` follows). A name is judged alike whether the handler reads it or not, since it could. Where the handler names no error
  (`OwnCatch.names`), nothing can read the error, so it holds nothing there and may borrow what ends with the `try`: it is
  dropped, in no order that the language promises, and the drop of a value reads nothing of what the value borrows, as no
  code of the program runs when a value dies. An error with a destructor, which could read it, cannot be dropped, so it
  is named (`E3919`). A payload binding, the variable of a `for` and a `let` bound to a borrowed result borrow what they stand for, so an error
  made from one over a value declared outside the `try` is sound; a capture of a closure is declared outside it. The
  variable of a `for` is followed to what the loop walks only where its element certainly lies there: an array or a view,
  a source that is its own cursor, or a collection whose cursor owns no storage (`ast.ownsLendable`), whose elements
  borrow what the cursor does. A cursor that owns
  storage may lend or make its elements from it, and ends with the loop, and so does the variable, as does the place of an
  element that lies in the words of any cursor that the loop makes. The error that an `await`
  fails with borrows what the error of the call without `async` would ("Coroutines: async and await").
- **A String literal is no temporary.** One with nothing interpolated, also in parentheses, is bytes of the executable's
  data, which last the whole run: a value or a view made of it, a cursor, an iterator or a slice, borrows nothing, so it
  may be bound, kept and returned as freely as an owned value. An interpolated String is made by its statement, and is one.
  A constant that lies in the executable's data lasts the whole run too, and so does a place lent from it, such as an element,
  so a value or a view made of either borrows nothing.
- **What it may not do** (`E3927`): borrow a temporary, which ends with its statement; be taken over by a closure or a
  behaviour, be put in an interface value, be bound by `if try` or `match consumes`; or stand for a type parameter that
  may not borrow.
- **Which type parameters may borrow.** A type parameter stands only for a type that holds no borrow, so that code over it,
  checked once, may store and return its values, except where that code is checked as code over a value that holds one:
  `Self` in an extension of an interface, and a type parameter of an interface that may borrow. One that the interface
  declares with `uses` may borrow when a `where` bounds it, its own or that of an interface it extends, and (a) an instance
  requirement of the interface returns it by value, alone or inside its result type, as `Iterable`'s
  `createIterator() returns Iter` hands out a cursor, or (b) the interface passes it to a parameter, of an interface it
  extends, that may borrow. A `returns borrowed` result and a parameter of a requirement do not count. So a bounded `T` with
  a requirement `first() returns T` may borrow, since that signature cannot be told from `createIterator() returns Iter`.
  Every other parameter is like any type parameter: an extension of
  `interface Bag uses T where T implements Hashable and Copyable`, none of whose requirements returns a `T` by value, may
  store and return a `T` and make a `FixedArray with T`, and a conformance that binds `T` to a type that holds a borrow,
  such as a cursor or a view, is `E3927` at the conformance, naming the parameter. The check of a type argument waits for
  the verify stage, when every type's fields are declared.

### Function values

A function type is written with `function` and always named by a typealias, as in Maxon:
`typealias UnaryOp = function(Score) returns Score`, with a convention before a parameter's type where it has one
(`function(mutates Tally)`), no `returns` for one that returns nothing, and `mutates captures` at the end for one whose
values may change what they captured (`function() returns Count mutates captures`). A function value is a value of one: a
function named without a call (`apply(double, x: 4)`), or a closure, an anonymous function whose body is one expression,
`function(n Score) gives n + offset`. A function type has no `throws`, so a function that throws is not a value (`E3101`),
and neither is a generic or built-in function or a method: pass a closure that calls it. A value fits a function type with
the same conventions whose parameters it takes at least as wide (exactly, for one passed by address), whose result
takes what it returns, and that mutates its captures only if the type allows it (`E3005`). For integers the ranges decide,
whatever the aliases, as in maxon: a function over an `Integer` stands where `function(int(1 to 5))` is expected and one
returning a `Byte` where `function() returns Integer` is, and a function over an `int(1 to 5)` is refused where
`function(Integer)` is expected. A closure written where a
function type is expected (an argument, a `return`, the value of a typed place, a cast) may leave out its parameters'
types and its result, which it takes from that type. A parameter written without a type takes the type's parameter whole,
its convention with its type (`function(s, n) gives s.record(n)` where `function(mutates Session, Count)` is expected),
and a convention it writes must be that one (`E3005`); a parameter written with a type keeps the convention it writes.
Anywhere else a parameter without a type is `E2015`. A closure with no `returns` takes the type its body gives,
widening bare numbers to the unnamed type of their family. An integer constant or an unnamed integer range
takes the signed 64-bit word, or the unsigned word past `i64.max`. A float constant takes the unnamed float.
The same rule applies to each part of a tuple, the elements of an `Array` and the keys and values of a library
`Map`. Named types, including aliases the expression keeps, stay as they are.

So `var f = function() gives 0.5` accepts `f = function() gives 2.0`. Given `typealias Ratio = float(0.0 to 1.0)`,
if `takeR` takes a `Ratio` and `runR` takes a `function() returns Ratio`, both `takeR(f())` and `runR(f)` are
`E3005`. Write `function() returns Ratio gives 0.5`
or pass the closure directly as `runR(function() gives 0.5)`.

The expression alone gives the result, and a `return` inside it (in a `try`'s `otherwise`, or in its handler block) is held to
that result as in a function that states it: with `num()` giving a `Percent`, `function() gives try num() otherwise return 4000`
is `E3005` at the `return`, and `otherwise return n` with a wider `n` is `E3057` until it is narrowed (`try n as Percent`).
Where the expression only panics, the closure names the result that such a `return` gives, or for a bare `return` is written for
a function type that returns nothing (`E2015`).

The inferred result of a closure keeps the alias that its operands share.
`function(n Tally) gives n + 7` returns a `Tally` and fits `function(Tally) returns Tally`, its arithmetic held to the
alias as any value given where one is declared (`E3057` where it may leave it, without a `try`). The alias reaches through
a conditional whose branches' aliases share one and through each element of a tuple literal (`check.keptAlias`), so
`function(a Num, b Num) gives (a + 1, b + 2 if a > 5 else b)`, with a `try` on each sum, returns a `(Num, Num)`.

**Brands.** A typealias of a function type at the top of a module is a type of its own, a brand, as in Maxon: two of one
shape (`Handler` and `Callback`, each `function(Count) returns Count`) do not take each other's values (`E3005`, naming
both), at any depth (a parameter of type `Handler` in a function type is not one of type `Callback`). A closure and a named
function carry no brand of their own and fit every alias of their shape, and so does a function typealias in the body of a generic type, which
spells the signature that its instances share; but where a brand's parameter or result is a tuple whose items carry brands
(`typealias Visit = function((Xs, Item))`, which its declaration records as a tuple's), a named function, or a `let` bound to
one, given as an argument there fits only if its tuple at that position carries no other brands (`E3005`, `expected
'fn((Xs, Item))', got 'fn((Ys, Item))'`), as maxon's function types compare their tuples, brands and all. Any other position
is compared by its type, as maxon compares an instance of a generic type whatever its typealias, so a `function(Xs)` takes a
named function over `Ys`, and a closure is not held to the tuples' brands. A call of a value of the alias takes and gives
the brands that the alias writes at its positions, where the function that the call is known to run declares none there
(`check.calledValueBrand`). `h as Callback` re-brands a value of the same shape (another shape is `E3005`), and so does
a `return` without a cast. A `mutates` parameter of a brand takes a variable of its shape that holds no other
brand, since a value it writes there fits the variable. A conditional of a branded value and an unbranded one of its shape is of the brand; of two
brands it is `E2028`. A message names a function type by its brand where only the brands differ, and by its shape
(`fn(Count) returns Count`) where more does, as Maxon's do.

**Brands of generic instances.** A typealias of an instance of a generic type at the top of a module is a brand of the
instance, as in Maxon: `typealias Xs = Array with Integer` and `typealias Ys = Array with Integer` are one type, with one
layout and one compiled body, under two brands, and a value of one does not reach a place of the other (`E3005` at an
argument, a store, a struct literal's field and a payload; `E2028` at a conditional, `E3005` at a match's arms and `E3059` at
an `otherwise`) until `xs as Ys` re-brands it, which costs nothing and which `fix` writes. A re-brand (a cast that retags,
`Typing.rebrands`, `ast.rebrandsPlace`) is its operand's place under the other brand: it lends the place wherever the operand
would be lent (a `let` or `mutates` parameter, a receiver, a call that lends a borrowed result, the `return` of a method
that lends one, whichever way it takes `self`) and moves it only where the
operand would move, so `String.from(u as ByteArray)` reads a borrowed `u`, and exclusivity (`E3186`) and moves (`E3102`) see
through it. Every module's typealias and the
library's are brands alike, whatever their visibility. Two brands conflict by their names only where the two typealiases
name one instance, and by their parts wherever both have parts (`check.brandMeeting`, a table over the kinds of brand):
the parts of a handle or an owner are its service's arguments, those of a view its array's element, and that of a fixed
array its element, whatever count it states. A merge keeps at each part what either side holds, and is named by the typealias
of its own type (`check.mergeTypeName`): by the view's beside a slice, which keeps its array's, and by that of the fixed array
that states no count beside one that states it (`three() if c else sized()` is a `Sized` in either order). A value that
states its count and was made through a typealias that states none (`Sized.create(2)`) keeps that typealias's brand.
What carries one: a parameter, a field, a payload and a result as declared (by a typealias, or by the arguments of an
instance written out), a local, a variable declared without a value as its written type, a closure's written parameters and
result, a field that writes no type as its default's value, a module-level `let` and a `static let` as its value, a match
binding as its payload, a written `Self` wherever a member declares it (a result, a parameter, a field, a payload, an
argument of an instance), and so the generic type by its own name, bare or at its own parameters in order, or a handle of
its service (`check.namesOwner`), as what the member is seen through (the receiver, the typealias of a static call or of a
read of a `static let` that each instance has, or the left operand of `==`, as `equals`' operand is), the Reply of
`reply.later()` as what its message writes for the result, a cast as its
target, and a name bound from any of these, by a `let`, a for, a destructuring or an `if try`. A bare name of a field
carries what `self.field` does. A closure's capture carries what the variable it captures does, and a captured `let` of a
function holds a call's arguments as the `let` does; a store in a mutating closure into a variable that it captured is a
store into that variable. A promise carries what its `await` gives: the send of a message the brand its header, or
the requirement it is sent by, writes for the reply, and an `async` call that of the call's result. A handle and an owner of
a generic service that declares a typealias in its body, or of a typealias of the service that writes a branded argument, carry a
brand of the typealias it was spawned through, of a kind of its own (`ast.isHandleBrand`), by which a typealias of the body (`IntPool.Idx`) that a message gives or takes is told
apart. Two of one instance spawned through two typealiases do not merge where the service declares a typealias in its
body, or where the two write different brands for an argument, and a message names each by its type with `(of APool)`,
since no type spells it; either fits a typealias of the handle (`AHandle`), which is a brand as of any
instance. A handle of any other carries none. The payloads of `T.request`, `T.Message` and the error of a
send that gives its arguments back carry their parameters' brands. A frozen value's brand is of the parts of its type, so a read
through it, an element, and the place it is lent to where what it holds is wanted take the brand of what it holds
(`check.heldBrand`). A literal, a call whose result names no brand and no
type parameter that an argument brands and a merge of values of no brand carry none, and fit any brand; any value fits a
place of no brand. An instance written out carries the brands of its arguments (`ast.ModuleTables.partBrands`,
`ast.partsBrandOf`), which meet a typealias of the instance, and another instance written out, argument by argument, so
`Array with Xs` is not `Array with Ys`; one whose arguments carry none has none. An argument that carries none has the brand
that a bound of the generic type gives it: under `where S implements Source with I`, `Hold with (YSrc, Array with Count)` is
`Hold with (YSrc, Ys)` where `YSrc` implements `Source with Ys`. Each part is joined with what the bounds bring it until no part
gains a brand, as a call's type parameters are, by the one function (`check.bringBounds`), where the instance is written
(`check.filledBrand`), so that no read of it has to; a bound that conflicts with what is written, or with another bound, is
`E3005`. The `where` of a conditional extension bounds what its clauses and its own bounds write as well. The head of a
conformance, an `extends` and a bound write brands as any type does, by a typealias of the instance too (`ast.headBrandAt`,
`ast.ExtConform.brand`, `ast.ParamBound.brand`), and a type that implements an interface has at it the brand of its head,
seen through the value (`check.implementedThrough`), never that of its own arguments: a place of the interface, a bound, a
merge and the requirement that a method meets are judged by it, and a generic body sees the members of its parameter through
the bound's. The `where` of an interface says its bounds at the brands of what names the interface: a head, an `extends`, a
bound or a typealias that writes `Links with (Xs, YSrc)`, where `interface Links uses E, M where M implements Source with E`
and `YSrc` implements `Source with Ys`, is `E3005`, and a type parameter that a bound names there, the `M` of `L implements
Links with (Xs, M)`, is bound by `Source with Xs` (`check.impliedBounds`), also through an interface that the named one
extends. All the bounds of one parameter count together, written or so implied, wherever each stands: on its type, on an
extension or on a method. Those that reach one interface are joined at it part by part, in no order (`check.agreedThrough`), a
bound that names its own parameter among them, and the `where` of an interface says its bounds at what the joined bounds say,
until no part gains a brand (`check.fillPlaces`), so under `where A implements Chain with (Array with Count, B), A implements
Source with Xs`, where `interface Chain uses E, N extends Source with E where N implements Source with E`, `B` gives an `Xs`. Two
parents of one interface are joined likewise. A part that an interface writes bare in its own `extends` or `where`, and that
nothing there names, is bare for every type that implements it. Two heads of a type, its extensions' among them, two bounds of a
parameter or two parents that write two typealiases for one part of one interface are `E3995` at the later
(`check.refuseHeads`, `check.refuseSeenHeads`, `check.refuseClaims`), whatever the conditions of the extensions, as two that bind
it to two types are. A typealias of the interface's instance that a head, an `extends` or a bound names counts by the brands of its
arguments alone
(`check.argumentsAlone`), so what meets it is no other to a second typealias of that instance. A member that an
extension of the interface adds is seen through the same brand, a written `Self` excepted, which stays the receiver's
(`check.noteInterfaceThrough`), and the extension's `where` is held at the receiver's brand and then those
(`check.addedArgumentsBrand`). A call that infers a type parameter binds it to the type with its brand, so its result
carries the brand wherever the declaration writes the parameter, also of a case or a static of a generic type named
bare: the values given to it are joined at once, in no order, two brands of one type are `E3005` at the later written
value, and a function's parameters and result count only where no value brings one (`check.inferredBrands`, which
records them at the call), where two functions that give two brands are `E3005` at the later. A spawn through a service's bare name is of the brand that the factory's call infers (`check.spawnedBrand`), and a `FixedArray.create` named bare takes a place's length and no brand of it. Its bounds are held at that brand and at each that its arguments bring it, also through their
parts, a literal's entries and a function's parameters and result. A conformer brings a parameter that is bound to an
interface the brand of its head, and a parameter that only a bound names takes that of the argument's conformance. A
merge of values of one type is the join of their brands (`check.joinBrands`), each merge within it recording its own. A brand
is a name, the typealias of the instance or none, and a brand for each part (`ast.ComposedBrand`): the join keeps the name
that either side carries and joins each part, and two sides conflict where both carry a name and the names differ, or where
two parts do. So a merge is the same in every order, and goes to a place exactly where each of its values does.

**A member seen through an instance.** What a use has of a member of a generic type through a value or a typealias of an
instance (`XsBox` for `typealias XsBox = Box with Xs`) is decided in one place (`seenBrand`), for a field, a result, a
parameter, a payload, an element and an error alike, also of a requirement called through a typealias of an interface. A brand
that the member's declaration writes is its own. A result that is the generic type at other arguments or in another order
(`flip() returns Pair with (B, A)`) is an instance written out, so it carries the brands of its arguments, read at the
instance. A type parameter
is the argument that the typealias writes for it, which the typealias records with its parts (`ast.ModuleTables.partBrands`), so
`box.held` of an `XsBox` is an `Xs` and `XsBox.create(ys)` is `E3005`. So are the elements of the library's collections (`Slots
with Xs` gives and takes `Xs`, `Map with (String, Xs)` its values, a map's `for` its entries' parts and a map literal its keys
and values). A `for` that walks through a cursor gives each element what the cursor's `current()` declares, read at the
collection's arguments, so a user's iterable is seen as a library one is. A typealias of the generic type's body is the
instance's member (below). A tuple or a promise is each of its parts so, so `(T, Count)` through `XsBox` is `(Xs, Count)` and
`(Idx, Count)` through `IntPool` is `(IntPool.Idx, Count)`. The head of the construction of a case (`XsCell.held(x)`,
`XsCell.empty`, `IntPool.request.use(1)`) is a typealias as any: the payload is held to it, and a match binds the payload as
seen through its subject. A call of a `let` bound to a named function gives what the function declares. A nested typealias of an instance is no
brand of its own: a value of it carries those of its arguments, as one written out does. A function type and a
closure value carry none of an instance's brands, and a call of a `let` bound to a named function or to a closure, or of a
closure where it is written, takes and gives what that declares.

**Errors.** An error that is an instance of a generic type (`union Fail uses T implements Error`) carries the brand that its
`throws` writes, to the handler that names it, to the payloads it matches and to the await of a promise of it. `return` re-brands;
`throw` does not, nor does a `try` that passes a failure on: an `XsFail` leaving a function that `throws OtherFail` is `E3005` at a
`throw`, which `as` re-brands, and `E3059` at a `try`. A `try` block that names its error takes one brand of it (`E3991`), the
join of those of the errors it catches (`check.noteCaught`), and a
method meets a requirement only where the two declare the same brand of the error (`E3016`).

An array literal at a place of a brand (an argument, `Rows from [b]`) has each element judged against the brand of the place's
elements, as `push` judges it. A literal written with a head (`B from [1]`) has the head's brand wherever it stands, an element,
an argument or a parameter's default, which is judged as an argument written there; one with no head carries none. A literal
passed to a parameter written out (`Array with Xs`, `Map with (String, Xs)`), through a typealias of the type's body, or
`Array with Element`, has its elements, or its keys and values, judged so too (`takenElemBrand`, `refusesElementBrands`). A
tuple and a promise keep the brands of their parts: a parameter, a field, a result or a cast's target written `(Xs, Item)` or
`Promise with Xs` records them (`ast.ModuleTables.partBrands`, `ast.partsBrandOf`), as the send or the `async` call that
makes a promise records what it gives. A tuple literal carries those of its items, an item read out of a tuple or bound by a
destructuring carries its brand, and a tuple or a promise of other brands does not go where one is declared (`E3005`, naming
both, `'(Xs, Item)'`, `'Promise with Xs'`). A typealias of a tuple is a brand of its own, named by it in messages (`XPair`
for `typealias XPair = (Xs, Item)`, `PX` for `typealias PX = ((int, int), int)`), whose items' brands its declaration records;
two tuple brands meet only through their items' brands, so one whose items carry none refuses no value. A typealias of a
promise records what it gives too, and is a brand as of any instance: two of one promise do not meet, and a promise of no
typealias meets one by what it gives. Each
name and part of a `var`, an item of a tuple included, takes the brand of the first store that brands it and keeps it
(`check.storesBrand`): every store into the `var` or into an item of a tuple that it holds (`check.storedPlace`), the
initializer among them, is judged against what that place holds and joined to the `var`'s brand (`check.joinsStored`), a
conformer bringing an interface's place what its head writes (`check.brandAtPlace`). A store through an argument or a field
of the value, as `rows.push(ys)` and `cell.value = ys`, gives the part no brand. A `mutates` argument is a store of the brand
that the parameter has at that call (`check.takesLentBrand`, in the check of the body, also where another module declares
the callee and the verify binds the call). Where a store is of another `var` of no brand yet, it brings the brand that
`var` settles on, settled at the end of the function, part by part: an item of a tuple that a `var` holds, at any depth,
and else the `var` (`check.settleFlows`). Parts that wait for each other are a ring, which the earliest store in source
order that brings a brand from outside it settles (`check.settleRing`). A refused store names the line that gave the brand
(`check.noteGiver`).
Each use of a `var` is judged by all that it takes, one before a store too: a body in which a `var`'s brand grew after a
use of it was read is checked again with the `var` declared with it (`check.checkBrandedBody`). `return` re-brands as it
converts. The elements of a typealias written through another, `typealias Rows = Array with Row`, are `Row`s: a `for`'s
variable over a `Rows`, an element read out of one (`get`, `first`, `pop`) and what `push` and `set` store into one carry that brand, which the typealias records in declare
(`ast.ModuleTables.elemBrands`), since brands share the instance. A view of a value (`xs.managed`) carries the view of its
brand, which only a view through the same typealias meets. A slice of an array (`bytes.slice(a, endIndex: b)`, and a slice of
that view) carries the array's own brand, as maxon's slice, which copies, returns `Self`, so a slice of a program's `Bytes`
is refused at a built-in's `ByteArray` view (`String.from`, the crypto built-ins) until its array is
re-branded, `(bytes as ByteArray).slice(a, endIndex: b)`, which `fix` writes on the receiver; a slice of an array of no
brand carries none. A parameter declared `ArrayView with Byte`, as `File.writeBinary`'s `content` is, takes the slice and
the array as they are. The array that a view's `toArray` or `source` gives is of the viewed array's brand
(`check.crossedBrand`). A call of a `let` bound to a named function takes that
function's parameters' brands, and a method meets an interface's requirement only where the brands both declare agree
(`E3016`). Only the check knows brands (`ast.Brand`, the handle of the typealias's declaration): the type table, the IR, the
instance table and the code see the instance. A typealias nested in the body of a type brands only a field declared with it, as in maxon: reading the field gives its brand and storing a value of another brand into it is refused, while a local, a parameter or a result written through it carries no brand of the typealias. It reads as what it is written as, so through a nested typealias of a tuple or a promise they carry the brands of its parts.

**Brands of the typealiases of a generic type.** A scalar typealias (an `int` or a `float` range, or `bits(n)`) that the body of a
generic type, or an extension of one, declares is one type, the declaration's, and every instance has it: its values carry the brand
of the instance typealias they came through, `IntWrapper` for `typealias IntWrapper = Wrapper with Integer`, written
`IntWrapper.Idx` in messages. A value of `IntWrapper.Idx` does not reach a place of `OtherWrapper.Idx`, though the two
instances are one type (`E3005`, `expected 'OtherWrapper.Idx', got 'IntWrapper.Idx'`, at an argument, a store, a field and a
join as any brand is), until `as OtherWrapper.Idx` re-brands it, which a cast of one instance's value to another's does. What carries the brand is what carries the brand of a typealias of an
instance (a parameter, a field, a result as declared, a local as its value, a cast as its target), the instance being the
receiver of the call, or of the field read, that the member typealias is declared through (`w.getTag()`, `w.tag`), or the typealias
the member is written through (`IntWrapper.Idx`). A value that came through no instance typealias has no brand and fits every
instance: a literal, `3 as Wrapper.Idx` (the bare generic name, which spells the member and brands nothing), and the result of a
call that declares `Wrapper.Idx`.

A typealias of an instance names every typealias of its generic type at that instance, in a type and at the head of an expression:
`IntWrapper.Items`, where `Wrapper uses T` declares `typealias Items = Array with T`, is `Array with Integer`, what `Items` is inside
`Wrapper with Integer`. So it is one type with the member of another alias of the same instance, and a member that is not scalar
is no brand of the instance. What it is made of has the brands of the instance's arguments, as a field of that type read
through the instance has, at every written place and at the head of an expression (`check.memberThroughBrand`); the members
that an interface's extension gives each conformer have those of what the conformer implements the interface as. Through the
generic type's bare name such a member would be over parameters nothing names, and `Wrapper.Items` is `E2015`.

**What a closure captures.** A closure's body is a function of its own that sees the variables around it by capturing them when the closure is made. A closure
never copies what it captures on its own:

| Captured | Effect |
|---|---|
| a scalar | copied into the closure, as any scalar is |
| a local that owns its value (or a `consumes` parameter) | **moved** into the closure, which owns it from then on: using the local afterwards is `E3102` (`its ownership moved to the closure that captures it`), and so is capturing it in a loop; a value with destructors cannot be captured (`E3919`), nor one that is or holds a promise (`E3141`) |
| a borrow: a `let` or `mutates` parameter, `self` in a method, a match binding, the variable of a loop over a collection, or what an enclosing closure captured | **borrowed** by the closure, which holds the borrowed reference and neither copies nor drops it, so the closure sees every later change to the value's parts |
| in a mutating closure (one written for a type that `mutates captures`), a variable that can be changed: a `var`, a `mutates` parameter, `mutates self` | **borrowed**: the closure holds the variable's address. It borrows one that its body changes, itself or in a closure within it, to be changed, and its writes are the variable's; one that its body only reads it borrows to be read |

A scalar that is lent to be changed (a `mutates` match binding, the variable of a `for mutates` or a parallel loop) is copied
too, and a mutating closure only reads the copy, whose change would never reach the place: changing it is `E2013`, as for a
binding that is a record.

In a mutating closure, what the closure owns (any other scalar it copied, a local that moved in) is its own state: the body
changes it in place, as a `mutates` parameter, the value lives in the closure, and each call sees the writes of the one
before, so a function may return a counter (`let count = 0 as Count` and `function() gives increment(count)`). Replacing
it drops the value it held. Such a closure borrows nothing because of that state and may escape; one that also borrows to
change a `var` does not, and `E3925` then says to declare the variable with `let` so that the closure owns it. The body
reads every other capture as a `let` borrow of what the closure holds, since it may be called again: it cannot move it,
and changing it, or passing it to `mutates`, is `E3210`, Maxon's refusal of a function value that writes what it captured
where its type does not declare `mutates captures` (in a mutating closure, of a capture it borrows, `E2013`). A field named
bare in a closure inside an instance method (`count` for `self.count`) is a field of the receiver, which the closure
captures as it does for `self.count` written out.

**A closure that borrows does not escape.** A function value holds a borrow when its closure captured one, when it
took over a value that holds one, and when it is borrowed itself and its origin is unknown: a `let` or `mutates`
parameter of a function type, or a function value a closure captured. One that is owned (a `consumes`
parameter, a field, an element, the result of a call that lends none back) holds none. A tuple with a function value
in it holds what that value holds. A value that holds a borrow may be called, bound to a
local with `let`, `var` or `if let` (which ends with its scope, inside the scope of what it borrows), given on by a
conditional, a `match`, a `try` or a cast, captured by a closure that does the same, and passed to a parameter of a
function or a method that borrows it. An arm of a `match` or a side of one of the others gives on none that borrows
what ends with it, a binding of the arm among them. Storing it in a field, an element or a payload, returning it,
assigning it to a variable declared before it, passing it to `consumes`, copying it with `clone()`, passing it where a
type parameter stands (a parameter whose declared type is a type parameter of the callee, or a tuple with one at the
function's place, whatever the convention, with `async` or without: the generic code, checked once, may store, clone
or return what it is given there) and passing it to a call of a function value that can keep it or give it out are `E3925` at the place it escapes, naming the captured borrow and the
fix: clone the value into a local first (`let copy = value.clone()`) and capture that. `maxon fix` writes it for a borrowed parameter of a type that can be copied, as `let name =
name.clone()` on the line before the closure's statement, which the closure then owns; where the block reads the name
again after the closure, which the clone moved into it, it writes nothing. A parameter of a function type that
mentions a type parameter (`map`, `filter`, `sortBy`, `function(T) returns U`) only lends the value, so a closure that
borrows may be passed there. For a borrowed parameter of a function type the fix is to declare it `consumes`, which
`maxon fix` writes: a `consumes` parameter receives only values that own what they hold, which may be stored and
shared.

While a function value that borrows lives (the scope of the local it is bound to, or the rest of the call that it is an
argument of or that runs it), what it borrows is held as a match subject is (`E3186` otherwise): a variable it reads may not be replaced
as a whole, or changed by a method or a `mutates` argument that takes the whole, though its parts may change; no part of what
it reads, and nothing that part lies in, may be moved out, also where the place is assigned again before the next call
(`exchange` takes what a place holds and leaves another value there), while a part that it does not name moves as ever; and what a
mutating closure changes, a variable or a part of one, may not be read, changed, moved or captured again by anything else,
`self` among them, named or by a field. What can be replaced is a `mutates` parameter, a variable lent a place to
change (a `mutates` match binding, the variable of a `for mutates` or a parallel loop), and the `self` of a union, a
String or an `extension` of an interface (`check.mayBeReplaced`); the `self` of a record or an `Array` stays where it
is, so its methods may be called. What can be moved out is a part of a `var` that a mutating closure reads, and the `self` of a
destructor or a part of it.

**What a function value borrows is told part by part, and is the same wherever the value waits** (`check.lentBorrows`):
the places that the closure's body names, each to read or to change, by what the body does with that part.
`self.names` in the body borrows that part and leaves `self.notes` free; `self` alone borrows the whole. A function
value holds them whether it is written in the call or bound to a name before, chosen by a conditional, a `match` or a
`try`, cast, or captured by another closure, and where a closure is written what it only reads need only be readable.
So:
- in one call, a place that a function value borrows, given to the call or called by it, may not overlap another argument or the
  receiver, or what another function value of the call borrows, where either of the two is changed (`E3186`);
- an `async` call lends its coroutine what each of its function values borrows until the promise is awaited, and the
  promise is tied to it (`E3212`): a place that one reads may be read, but not changed, moved or passed `mutates`
  (`E3943`), one that it changes is not used at all (`E3102`), and no other function value that lives may reach either
  so (`E3186`). A closure written in the call that borrows may be given to a `let` parameter of it, as a bound one
  may;
- the body of a parallel loop that changes a part of its element calls no function value that borrows what overlaps
  that part from around the loop, and gives none to a call (`E3962`, `check.requireIterationsApart`): another
  iteration changes it meanwhile. What an iteration declares, and its own element, a function value may read;
- the body of a walk of a drain calls no function value that borrows the array it walks, or what that lies in, and gives none to a
  call (`E3186`, `check.requireNotDrained`), as it does not use the array itself: the slots that the walk has passed hold nothing
  until it ends. The function value may be called before the walk and after it;
- a closure changes nothing that a `let` it captures is lent from, whether it borrows the place that it changes or owns it
  (`E3186`, `check.requireLetsApart`): it reads the `let` after the change, at the latest when it is called again.

**Ownership of a function value.** A closure of a type without `mutates captures` is immutable, so its value is never
moved: binding it, storing it, passing it to `consumes` and returning it give another value that shares the closure (the
closure's count says how many), and the place keeps its own, as Maxon's copies share (`var g = f`, `f.clone()`). Each
value is dropped where its owner dies, and the last one frees the closure, which drops what it owns and nothing it borrows.
A function value that captures nothing, a function named as a value or a closure with no capture, is a box in the program's
data: it is never allocated, counted or freed.

**A closure that is only lent lies in its caller's frame** (`check.framesClosure`), and makes no allocation. It is a closure
that captures something, written, in a function's body, at a call that says what it runs by a signature (a function, a method, a static, generic
ones and calls through a bound or an interface among them; no `foreign function`, and no call of a function value), given
to a parameter declared with a function type that only borrows it. Its type does not mutate its captures, neither the call's result nor its error
can hold a borrow or a function value, a `returns borrowed` result is not lent from that parameter, and its statement hands
no temporary on: the call is not started by `async`, awaited where it starts or not, and is in no argument of an `async`
call that a later statement awaits and in no side of a `try` that lends a place. The statement's end, a `return`, a `throw`
and a callee that fails end such a closure and drop what it owns, when every copy the callee made of it is gone. Every
other closure that captures something is a box on the heap.

A value of a type that `mutates captures` has one owner, as a record has, since two values sharing its closure would be
two names for one changing state: binding it, storing it, passing it to `consumes` and returning it move it (using it
afterwards is `E3102`), and `clone()` of it, or of a value that holds one, is `E3918`. Calling it changes it, so the
callee must be a place the caller may change: a `var`, a `mutates` parameter, a field or an element reached through one,
or `mutates self`; anywhere else (a `let`, a borrowing or `consumes` parameter) the call is `E2013`, which `fix` resolves
by declaring the `let` with `var` or the parameter `mutates`, as for a change (a `consumes` parameter is moved into a `var`
first), and through a capture of a closure whose type does not mutate its captures it is `E3210`. A new value, a closure or a call's
result, may be called where it is made and passed to a `mutates` parameter, which changes it for that call alone. A value
of a type without the clause fits a mutating type; held there, it follows that type's rules, though the closure it shares
changes nothing.

**A lent function value does not outlive its call.** A `let` or `mutates` parameter of a function type, or of a tuple
type with a function type in it, is only borrowed, and so is what is taken from it: an item `t.0`, a destructured item,
a `clone()`. The same holds of a tuple that a call lends back, as `pair(f, n: 1).0` where `pair` is
`returns borrowed (Reader, Count)`. None of these is returned, stored, thrown, copied, passed to `consumes`, passed
where a type parameter stands or passed to a call of a function value that can keep it or give it out (`E3925`), and the promise of an `async` call that
may call one, chosen by a conditional, a `match` or a `try` among others, stays in its scope (`E3212`). The way out is
`consumes` on the parameter, which receives only values that own what they hold. A call through an interface or a bound
is judged by the types that the requirement declares, so a method that only borrows a parameter that it declares with a
type parameter does not meet a requirement that declares a function type there (`E3016`), as an extension's
`function take(f E) returns E` does not meet `function take(f Reader) returns Reader`.

The code of a function value may be a closure over a type parameter, which its type does not tell, so a call of one is
judged by where that code can leave what it is given (`ast.wayOut`): its result, a `mutates` parameter, and
what it captured where the type `mutates captures`. A result or a parameter is such a place where its type may hold a
function value (`ast.mayHoldFunction`): a function type, an interface, a type parameter, a promise of anything, whose
coroutine holds what its call was given, and a tuple, a record, a union, an array, a frozen value, a view or a cursor with
one of them in it. So `runner(f, 7)` of a `function(Op, Count) returns Count` takes a lent `f`, and `e(f)` of a
`function(Reader) returns Reader` does not. An `async` call of a function value is judged the same, and its promise is
tied to what the call was lent.

Where the type shows no such place, the closure is judged instead, at each instance of the code that makes it
(`ir.requireLentEnds`): one that is lent a value whose type mentions a type parameter, which stands there for a function type
or for a tuple with one, and may keep the value is `E3925` at that use (`ast.keptUse`). Code over a type parameter can keep it
where the type of the closure does not tell, as in an interface value that it sends to a service. The closure may leave the
value alone, read a part of it that holds no function value, and give it to a call of a function value that only borrows it
and whose type shows no place for it. Every other use may keep it: a `clone()`, an argument of a named function, a capture of
a closure inside it, an `async` call. The closure takes the value with `consumes`, and then receives only one that owns what
it holds. So `function(x T) gives Self.held(x)` is legal at a `String` and refused at a `Reader`, whatever it is given there.

The collection methods that take a closure (`map`, `filter`, `sortBy`) take it at a parameter of a function type, which
lends it, so a closure that borrows may be passed to them. A closure's purity and capabilities are not checked beyond its
writes (see "Where it differs from Maxon" in DIFFERENCES.md). maxon's `returns immutable` on a function type is a capability of its
regions, which are replaced here (see "Where it differs from Maxon" in DIFFERENCES.md): a function type returns `frozen with T` where its
result is shared.

### Generics

[Generics](regions.md#generics): a generic body is checked once, against its bounds, and each instance is lowered once.

```maxon
interface Shape
	function area() returns Count
	function grow(mutates self, by Count)
end 'Shape'

type Square implements Shape
	var side as Count

	function area() returns Count
		return try side * side otherwise panic("too large")
	end 'area'

	function grow(mutates self, by Count)
		side = try side + by otherwise panic("too large")
	end 'grow'
end 'Square'

type Box uses T
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'
end 'Box'

typealias SquareBox = Box with Square

union Packet uses T
	data(value T)
	acknowledged
	rejected(reason String)
end 'Packet'

function total(a T, b T) uses T returns Count where T implements Shape
	return try a.area() + b.area() otherwise panic("too large")
end 'total'

function wrap(consumes item T) uses T returns Packet with (Box with T)
	return Packet.data(Box.make(item))
end 'wrap'
```

-  **Declaring.** A function, a `type` or a `union` declares type parameters with `uses`: after the name of a type or
  a union (`type Pair uses A, B`), after the parameter list of a function (`function swap(mutates a T, mutates b T)
  uses T`). A `where` clause ends the line, after `implements` or `returns`, and names the bounds a parameter must
  meet: `where T implements Shape and Named, U implements Other`; `sendable` and `isolated` there are region bounds of a
  generic type's own parameters (see "A region bound" in DIFFERENCES.md, `E3215`). It constrains the declaration's own parameters, and
  for a method those of its type (`E3916` for any other), each once (`E3006`). A type, an enum or a union says which interfaces it implements with `implements`
  too: `type Square implements Shape, Named`. An interface lists method signatures, each
  with its receiver convention (`mutates self`, `consumes self`, `destructs self`, or none for a `let` receiver), and may name `Self`. It
  bounds a type parameter, and is the type of a value as well (see "Interface values"), unless a requirement names `Self`
  or is static (`E3905`); an alias, `String` or `bool` cannot implement one in its declaration. A requirement may be `static function`, which the type provides as a static function (a method in its
  place is `E3016`, as is the other way round); as in maxon it has no receiver to dispatch on, so a call of it through a
  type parameter, `T.make()` or `x.make()`, is `E3116`, and `T.make` as a value is `E2078`: it is called on a concrete
  type. `a == b` and `a != b` of two values of a type parameter call the `equals` that a bound of it declares
  (`Equatable`'s), and `<`, `<=`, `>` and `>=` the `compare` (`Comparable`'s), testing the case of the `Ordering` it
  returns, as maxon's do; each is `E3005` where no bound declares a method of one parameter that returns `bool` or an
  `Ordering`. Two values of one record type or one array type compare the same way through the type's own `equals` or
  `compare`, which it need not declare a conformance for (an array's `equals` is its conformance to `Equatable`, see
  "Primitives"), and a type without one cannot be compared (`E3005`), as in maxon; two Strings are equal by the built-in
  comparison of their bytes and ordered by the `compare` of their `Comparable` conformance. A type parameter's name stands for the parameter in an expression, over a declaration of that name. A method
  uses its type's parameters, and may declare its own with `uses` as a function does, as in maxon: a `static function`
  of any type (`static function larger(a T, b T) uses T returns T` in `type MathUtil`, or in `type Mid uses T`, whose
  static then has `T` and its own), and a method of a type with no `uses` list (`function describe(v T) uses T`). An
  instance method of a generic type that declares its own is `E2015`, as maxon refuses it. A call infers the method's own
  parameters as a generic function's (`t.describe(7)`, `MathUtil.larger(4, b: 9)`), a `where` on one of them bounds it as a
  function's does, and each instance is lowered once, its link name ending with its own type arguments
  (`Tally.describe[Count]`). Read as a value it is a method (`E2078`). `Self` inside a generic type is the type at its own
  parameters, and a literal of it is `Self{...}`.
- **Inheritance.** `interface Derived extends Base, Other` (before or after its `uses`) has the requirements of the
  interfaces it extends besides its own: a type that implements `Derived` provides them all (a missing one is listed
  `(from Base)` in `E3016`), and meets a bound of `Base`, as does a type parameter bounded by `Derived`, whose calls
  reach `Base`'s methods. An interface that requires again a method of one it extends has two requirements of the name: a call of it through a
  bound or a value of the interface means the one that takes as many arguments as it passes, as maxon picks it, and is
  `E3114` where both take that many. A chain that comes back to the interface is `E3091`. An associated type of `Base`
  is not `Derived`'s: `Derived`'s are its own `uses` alone, which a conformance or an instance of it binds and counts
  (`E2056`), and any `with` on an interface that declares no `uses` is `E2055`, wherever it is written. A generic `Base` is
  named with its arguments after `extends` and after `implements`: a bare one (`interface BiCursor extends Cursor`, `type
  K implements Cursor`) is `E2056` at the type reference, `'Cursor' declares 1 type parameter(s) and is given 0: write
  'Cursor with Element'`. An interface that means to take its parent's argument declares the parameter and passes it on,
  `interface BiCursor uses Element extends Cursor with Element`, as the library's `BidirectionalIterator` does: `implements
  BiCursor with Pos` then implies `Cursor with Pos`, and a type names the conformance to `BiCursor` alone. An inherited
  requirement reads `Base`'s at what `Derived` binds them to by the `with` of its `extends` clause, `interface IntWalker
  extends Walker with Ints` or `extends Walker with Extra` over its own `Extra` (one written with its own inside another
  type is `E2015`); `ast.inheritedBindings` answers them. So `type K implements IntWalker` needs no `with`, and a bound of
  `T implements BiCursor with E` types `Cursor`'s methods by `E`. The parents are declared after the
  interface's associated types (`check.declareParentInterfaces`). A bound or a conformance of `Derived` meets one of
  `Base` at the types it binds there, and a call infers through it. An interface, a type's conformances and a type
  parameter's bounds reach each interface at one binding: two reaches that can differ (`extends Base with W, Right with V`, or
  `implements Left with String, Right with Integer`) are `E3995` at the second, as are two that name one typealias of a type and
  another (see "Brands of generic instances"), and a type implements an interface once. Reaches
  that cannot differ (`Base with A` and `Right with A`, or `Integer` twice) are one reach, and an associated type of the interface
  that reaches it is that type alone, so `W` and `V` differ, and so do `W` and `Integer`.
- **`clone()` as a requirement.** `function clone() returns Self`, maxon's `Cloneable`, is met by the built-in `clone()`:
  the interface extends `Copyable` instead of requiring a method, so a type that implements it must be Copyable
  (`E3918`), and a parameter bounded by it, or by any interface that extends `Copyable`, may be cloned. Any other `clone`
  requirement is `E3006`, as a declared `clone` is.
- **Associated types.** An interface declares associated types with `uses` after its name (`interface Cursor uses
  Element`), which its signatures name. A type binds them where it implements it, one type bare and several in
  parentheses, as any type arguments: `type IntCur implements Cursor with Integer`, `type Both implements Duo with
  (Score, Weight)`, `type Holder uses E implements Cursor with E`. Any other count, none included, is `E2056`
  (`type Broken implements Cursor`: `'Cursor' declares 1 type parameter(s) and is given 0: write 'Cursor with Element'`; any
  `with` at all on an interface that declares none is `E2055`), and each method is
  checked against the requirement with the bound types in place of the associated ones. A bare `int` or `float` names no
  range, so it binds none, wherever the binding is written (`implements Taker with float`, a bound, an `extends`): `E2061`
  or `E2062`, as for any type argument. The whole of a kind is `FullRangeInt` or `FullRangeFloat`, and a method's
  parameter or result meets a requirement over an associated type by the type it is bound to, itself. A bound binds them all
  (`where S implements Cursor with E`, `E2056` otherwise), so a call through it is typed in the generic body once:
  `s.current()` is an `E`. A call infers a type parameter that a bound binds from what the argument's declaration binds
  (`first(IntCur.create(5))` with `where S implements Cursor with E` takes `E` as `Integer`), and an argument whose
  declaration binds the interface otherwise than the bound says is `E3133`. A type binds an interface's associated types once: its
  declaration and the extensions that a module sees reach the interface at one binding, `E3995` otherwise (see "Inheritance").
- **An interface's `where`** bounds its associated types: `interface Iterable uses Element, Iter where Iter implements
  Iterator with Element`, after the `uses` and any `extends`, naming only the interface's own associated types (`E3916`
  otherwise). Code over the interface knows the bound without being told it: in an extension of the interface a value of
  `Iter` has `Iterator`'s methods, typed by `Element`, and a generic bound `where S implements Iterable with (E, I)` gives
  `I` the bound `Iterator with E` as well. A conformance that binds an associated type to a type that breaks the bound
  is refused at the conformance (`E3017` where the type does not implement the bound's interface, `E3133` where it binds
  it otherwise), so the bound holds wherever the conformance is used. A bound or an `extends` that binds one to such a type is
  refused the same, where it is written (`check.holdClause`); a type parameter that it binds has the bound instead. The `where` of an interface that it extends bounds the
  types it binds there as well, and a type parameter that it passes there has that bound in the interface itself, substituted
  and transitively: in an extension of `interface Walkable uses E, I extends Iterable with (E, I)` a value of `I` has
  `Iterator`'s methods, as if `Walkable`'s own `where` wrote the bound. A generic bound of the interface gives the parameters
  those bounds too. A parameter that these bounds, and the ones its own `where` writes, reach at two bindings of one
  interface is `E3995`. Which bounded ones may stand for a type that holds a borrow is in "Borrowing values". Where a type
  parameter of an interface lacks a capability, the refusal (`E3017`) does not ask for the bound in the interface's `where`
  if the bound would let the parameter borrow while a type argument of it in the module takes no borrow.
- **Instances.** A type names an instance with `with`: `Box with Count`, `Map with (String, Count)`, `lib.Packet
  with Count`, and a `FixedArray` its count before the element, `FixedArray with 3 Int`, which only it takes (`E2056`). One argument is written bare, several in parentheses, and an argument that is an instance itself is
  parenthesized by convention: `Packet with (Box with T)`. Their number is checked (`E2056`), except that inside the
  body, the `implements` clause or an extension of a generic type, another generic type written with no `with` binds
  its type parameters by name to the enclosing type's, as maxon's: `MapIterator` inside `type Map uses Key, Value` is
  `MapIterator with (Key, Value)`, and one whose parameters the enclosing type does not all declare is still `E2056`. A `typealias` names an
  instance, `typealias Counts = Array with Count`, or, with several arguments, `typealias Counts = Map with String, Count` (a bare list, which only a typealias takes), and is that instance, not a type of its own: `Counts` and `array
  with Count` are one type. Its right-hand side is an instance or another form `E2015` names, it may name other typealiases in any module,
  and one that names itself is `E2012`.
- **Nested typealiases.** A `type`'s body can declare a typealias, before or among its fields and methods:
  `typealias Items = Array with Element`, or `typealias Name = int(0 to 99)`. It is a declaration of the module like a
  top-level one, named `Pool.Items` in messages, with the type as its scope: the bare name spells it in the type's
  own body (a field, a signature, an expression such as `Items.create(0)`) and shadows a module typealias of the same name
  there, but not the type's own name, which stays the type in its body as in maxon, and the type's parameters are in scope in its target, so `Items` of `Pool with Element` is the instance at the
  type's own parameter. The body of a type with no type parameters has one instance, so its typealias of an instance or of a function type is also the bare name of that type in every file of the module (`Bag.create(0)`, `returns Bag`), as in maxon (`ast.indexFileScopeMembers`); a ranged or tuple one, one of a generic type, an interface or an extension, and a name that a declaration of the module or another such member takes, has none. Declaring one twice in a body is `E3061`. A field by which the type holds itself over a larger argument each time (`var kids as Array with (Nest with (T, Cell with U))`) is `E3184`, since its instances never end, where one whose arguments run out (`var kids as Array with (Pair with (A, Array with A))` in `Pair uses A, B`) is legal; so is one that holds another generic type over its own parameters that holds this one again, and the error is at the field, before the `E4014` of a type that contains itself. The rule is one for every type that holds others (`check.refuseGrowingTypes`): a payload of a generic union, and a parameter of a message of a generic service, whose request union and send error hold it, are refused as a field is. A handle, a function type, an interface value and a type parameter whose values its type never holds have a finite layout whatever they name, so growth through one is no error; a field that holds its own type so through a promise is, since what a promise gives is dropped with it. A payload, or several types together, may hold the type so through a promise (`node(next Promise with (Nest with (Array with T)))` in `Nest`): the declaration is legal, and `E3184` is at each place that would drop a value of the type or of what holds one (`check.lacksCap`), since the drop of a promise drops what it gives and would need drops without end. Such a value may be lent, moved, swapped out of its place and taken apart by a `match consumes`. An `interface`'s body declares
  them the same way, over its own parameters, and a requirement spells one by its bare name; the interface's typealias is no member that
  `Holder.Items` names (`E3011`), nor is it one that another typealias of the interface names (`typealias Nested = Array with Items` in it is
  `E3011`, `Unknown type 'Holder.Items'`), and a type that implements the interface declares its own. Not supported: a typealias in an `enum`
  or a `union` (the parser's generic `E2010`, as in Maxon). A scalar one in a generic type is a type each instance has, which its
  values carry the brand of the instance through (the brands of the typealiases of a generic type, above).
- **Typealiases of an extension.** An `extension` body may declare typealiases as a `type`'s does, `typealias Level = int(0 to 64)` or
  `typealias Pairs = Array with T`, over the type parameters of the type it extends, with `Self` the type. The bodies of
  the extensions of the type that its module writes, and the type's own body where its module declares the type (as in maxon), spell one by its bare name, and those of any module's extensions spell the typealiases that
  the type's own body declares as well. It is named from anywhere as `Type.Level` (`shapes.Counter.Level` for another module's type),
  in the places that take a type, and is a declaration of the extension's module, named `Counter.Level` in messages
  (`Array.Level` for an extension of the built-in `Array`): its own visibility, never the extension's. It is seen where the
  extension's methods are (see "Extensions"), and two
  extensions seen from one module that add one name to a type are ambiguous at the use, `E3942`, whichever modules they are in.
  One the module cannot name (its visibility does not reach the module) is no candidate beside one it can, and is refused as
  hidden, `E3008`, only where it alone has the name.
  The same name twice in the extensions of one module, or in an extension and in the body of its type, is `E3061` at
  the extension's declaration. An extension of an `enum` or a `union` declares none (`E2010`). A scalar typealias of an
  extension of a generic type is a type each instance has, as in the body of one. `Type.Level` names a scalar typealias of a
  generic type, with no brand, and any other typealias of one is `E2015` (write it inside the type or an extension of it, or name it
  through a typealias of an instance).
  What a conditional extension's declarations write outside its methods, the types of its typealiases and static lets, the
  `implements` clause's arguments and the `where`'s own, sees its `where` as its methods do, so
  `typealias Table = Map with (T, Count)` stands under `where T implements Hashable and Equatable`, the bounds `Map` asks.
  A function body written in a static let's value, a closure's, does not see it: it has the type's bounds alone.
  A typealias or a static let that checks only because of the `where`, a static let whose value drops what only the
  `where` makes `Droppable` among them, is named only where the `where` holds, as its methods are called: through an
  instance whose type arguments meet it, or by code whose own bounds do (the type's body, another extension and generic
  code among them). Elsewhere it is `E4006`, at the name, in the words a call of a method of the extension has there.
  One that checks without the `where` (a scalar typealias, `Array with T`, `Array with String`) is named through every
  instance.
- **Calls infer.** An expression writes no type arguments. A call takes them from
  its arguments' types (`swap(a, b: c)`, `Packet.data(x)`, `Box.make(x)`), and the ones the arguments leave open from
  the type the call's result must have where it is used: a return value, an argument of a function that is not
  generic, the value of an assignment or a field of a literal, and the branches of a conditional or a match that is
  one of these (`return Packet.acknowledged`, `Shelf{items: Array.create(0)}`). Otherwise a static function or a case is called
  through a typealias of the instance: `Counts.create(0)`. A static with type parameters of its own, called through a typealias of an instance, takes the instance's arguments and infers its own from the signature they fill in (`Readings.from(3 to 6)` over `from(source S) uses S, I`).

  A type parameter takes its type in this order, which the order of the arguments never changes:

  1. **From the arguments with a declared type**: every argument but a literal and a call that only literals fixed (4). Where several name one parameter, all of them
     are joined at once. Numbers give the nearest alias that all implement, and `E3180` where they share none; a float that
     no alias names, computed or chosen by a conditional, beside one of an alias gives the alias where it holds every number
     that no alias names, as in a literal of them, and `FullRangeFloat` otherwise (`pick(k, b: price())` over a
     `let k = 3.5 if c else 0.5` gives `Price`). Function values called alike
     give, at each parameter, the type that each of them takes, and for the result the type that holds what each gives
     (`function(int(0 to 10))`, `function(int(5 to 20))` and `function(int(6 to 8))` give `function(int(6 to 8))`). Any
     others give the one among them that all the others go into: an interface beside a conformer, a runtime-sized fixed array
     beside a sized one of its element, an owner's handle beside its owner, an alias, or the nearest that the numbers given
     share, beside an enum whose numbers it holds, a case written as the argument by its own number, and `T` beside a `frozen
     with T` where each argument that gives the frozen value is the whole argument of a `let` parameter, which is lent it, a
     literal beside such a value being read as `T`. A frozen value that a parameter consumes or changes, or that is a part of
     an argument, does not go into `T`, and is refused where it goes beside what it holds, which gives `T`; arguments that
     are all frozen give `frozen with T`. An interface value goes into no other interface, so two interfaces never join.

     Where there is none the arguments do not join, and the call is refused (`E3180`) as a literal of them is: at the later
     written of two of them, the same two in every order, naming the type parameter and the argument that gives the other
     type. An argument that is wrong by itself (an undefined name, a missing member) is reported instead, and a closure
     that names no type for its parameters is refused for that only where the others join or one of them is a bare number. A literal beside an argument of
     a declared type is no part of this join: it is built as `T` (4) and refused where it is written. An argument whose
     parameter no other shares the type parameter of is told what was expected of it.

     A type that no alias names, a function type (of a declared function, a closure, or a function value of an unnamed type)
     or a float that is computed or chosen, gives way to the alias that the place of the result names for the type parameter,
     where each of these arguments goes there as it is: `Packet.data(double)` returned as a `Packet with Step`, over a
     `typealias Step = function(Count) returns Count`, is one, as is `Array.filled(3, value: price() * 2.0)` returned as an
     `Array with Real` over all of the floats. Where one of them does not go there the arguments keep the type that they give.
     A closure is typed for its parameter's function type as soon as the place of the result says it, one that names its
     parameters' types too: in `Packet.data(function(n Count) gives 5)` as a `Packet with Step`, 5 is a `Count`.

     A call whose result is the type parameter itself keeps the type that its arguments give, and its place converts what it
     returns: `exchange(held, value: function(n Count) gives n)`, returned as an alias whose function gives more, is of the
     type of `held`. The place says the parameter there only where nothing else does: where every argument that names it is a
     closure, a written number, or a literal, a conditional or a `match` of nothing else
     (`same(function(n Count) gives 5)`). An array that a variable holds says it inside a literal too (`lastOf([steps])`).
  2. **From the bounds.** A type parameter that a bound binds an associated type to (`where T implements Base with X`) is fixed
     by the conformances the call's module sees of the argument's type, when they give one binding that agrees with the
     arguments already fixed; where two modules give it two, the bound leaves `X` open, and where the result goes, or an
     argument whose type names it, fixes it, and a bare number never chooses between the two.
  3. **From where the result goes**, for a parameter that only literals name: `take(later(("food", 12), b: ("coal", 3)))` over a
     `take(s Stock)` gives `T` = `Stock`, and each literal is built as one, as in `take(("food", 12))`. So is
     a conditional or a match of numbers: `Array.filled(1, value: 3.5 if on else 0.5)` returned as an `Array with Real` is one.
     A literal that the place converts, into the box of an interface, keeps its own type, and the result is converted.
  4. **From the literals**: a tuple, an array, a map or a byte string, a conditional or a match each of whose values is one
     of these, a number or a `let` of a literal of bare numbers, and such a `let` itself. So are the payload of a message and of a case made by its name
     (`Either.fromName("both", first: ("a", 1), second: stock())`). They join part by part, all that stand at one part at
     once: the declared types first, and then the numbers are fitted to what those join at. A part that a declaration gives, a variable or a
     cast in the literal, joins the others as arguments do, and a part that none gives is open, and takes the type that another
     argument gives there: `later(("bare", 1), b: ("lead", n))` over an `n` of `Amount` gives `(String, Amount)`, in either
     order. So is a type argument that only open parts fixed, of a case of a generic union or a message, or of a call of a
     generic function or static, that is written after no instance, as the argument or in a literal: `Packet.data(5)` beside a
     `Packet with Amount` is one, and `(Box.Message.put(5), 1)` beside `(WordBox.Message.put(1), 2)` is a message of
     `WordBox`. A `try` with an `otherwise` value and an `await` have the type of what they give. A literal's number that the alias of another literal's part does not
     hold gives the range that both span, as in an array, and one beside the alias of an argument is refused where it is written.
  5. The bounds, where the result goes and the bounds again, for the parameters still open.
  6. **From bare numbers alone**, whose type is the range they span: `pick(2, b: 1)` gives `T` = `int(1 to 2)`, `firstOf([1, 2])`
     over a `firstOf(a Array with T)` gives `int(1 to 2)`, and float literals give `FullRangeFloat`. A `let` of a bare number is
     the literal it holds (`let n = 100` passed as an argument is `100`). An argument whose integer type is a range that names
     no alias, arithmetic or a call that literals fixed, joins the span (`pick(n, b: 1)` over an `n` of `int(1 to 2)` gives
     `int(1 to 2)`, and `larger(larger(3, b: 9), b: 5)` gives `int(3 to 9)`).

  A part that every literal leaves open takes what the literals have there by themselves: a string, a character or a bool its
  own type, the bytes of a byte string `Byte`, floats `FullRangeFloat`, and integers the range they span, so
  `earlier(("a", 1), b: ("b", 300))` gives `(String, int(1 to 300))`. Inside another literal integers have the whole word where
  every argument nests them so, and beside one that does not the range that all of them span: `[[1], [2]]` as an array of
  what `[3, 4]` is gives an array of `int(1 to 4)`, in either order. The word is the one that holds what is written there:
  `both([(true, 1)], b: [(false, 18446744073709551615)])` gives an array of `(bool, int(0 to u64.max))`. An
  integer in a literal beside a float or a byte is read as one. Numbers of no common word (`-1` beside `u64.max`), an integer
  argument beside a float one, and bare numbers beside an argument that names the parameter only in what a function takes or
  gives, a closure, fix nothing.

  A character literal that a part of a literal writes beside integers is its code point, as in an array: `both(['c'], b: [t])`
  over a `t` of an `int(0 to 50)` gives an array of `int(0 to 99)`.

  A literal argument, or such a call, that is no value of its parameter's type once the type arguments are fixed is typed again
  as where that type is written: `exchange(e, value: ("food", 12))` over an `e` of `(String, Amount)`. Of several that do not go
  there the one whose type's name sorts first is told, as of the elements of a literal. A `let` above `i64.max` in them is
  `E2011` where they alone fix the type argument, as in one literal, and admitted by the alias of an argument with a declared
  type or of the place of the result. One whose type the place of the result gives is typed once, for that. One with no type by itself, a
  conditional between `("a", 1)` and `("b", 2)`, fixes nothing and takes the type the others give. So does any other argument
  with no type by itself, a case with no payload, a value built of one or a closure that leaves out its parameters' types, where
  its parameter names no type parameter or where the result goes gives every one that it names: it is typed for its
  parameter once the type arguments are fixed, as `take(Packet.data(Packet.acknowledged))` over a
  `take(o Packet with (Packet with Stock))`, and one that has a type by itself chooses as any argument does. With nothing to
  go by the call is `E3179` (`E3162` for a user-declared static called through a generic type's bare name), and where two
  bindings are the reason it names both.
  A static called through the bare name (`Box.probe()`) may leave
  a parameter of its type open where its signature never names it: the parameter is erased (`Builtins.erasedTy`), its
  bounds are not asked, and the one instance made at it is linked once as any instance is. A message of a generic service
  made where nothing names its instance leaves a parameter open in the same way, and takes the instance of a message it is
  joined with (see "The message union"), as two arguments of one type parameter are.
  Code that runs at an erased argument may move, drop, clone, store and collect its values. Three things need the argument,
  each judged where the instance is found (`ir.requireGiven`), after the instance's arguments are bound: its **layout**
  (`sizeof(X)`, the size of an array's element, or an instance constant of the library that asks about `X`, where `X` or the
  element is the erased type itself; a type built over it is one word), its **conformance** (a call through a bound on a value
  of it: a written call, an operator, an interpolation, a `for`, an `async` start) and its **identity** (putting a value whose type names it, at any depth, into an
  interface value, or recovering one as such a type; the arguments of a message union whose instances are one type name
  nothing). A need is `E3162` at the use that chose the erased argument, which is found by walking outward from the need
  while each use passes on a type parameter of the code around it; a generic body nothing instantiates is not judged.
  A default that a call leaves out runs at the call's type arguments, so a need in it counts at that call. A type parameter of a function that no parameter's type names is `E3179` at its declaration,
  since no call could infer it; one that only the return type names stays allowed, a call taking it from where the result goes.
- **Checked once.** A generic body is typed and checked for ownership once, where it is declared, whether or not
  anything instantiates it, and its errors are reported there and only there. Inside it a value of a type parameter
  has the methods of its bounds (`a.area()`, with `Self` read as the parameter; two bounds that declare one name
  are `E3114`) and what every type has: move and a borrow under any convention (a drop needs `Droppable`, see "Capabilities and
  destructors"). `clone()` only if the parameter is
  bounded by `Copyable` (`where T implements Copyable`, `E3918` otherwise). Nothing else: no field, no
  `match`. An operator on a value of a type parameter is its bound's: `==` and `!=` need `Equatable`, an ordering operator `Comparable`,
  and an interpolation of one a `toString()` that its bounds require, as `Stringable` does, or that an extension of them adds; without it the error is `E3005` for the operator and `E3016` for the interpolation,
  and each names the bound as its fix. A `T` has only its bounds, so copying it and letting it die each need one.
-  **Ownership over `T`.** A value of a type parameter is owned, movable and not a scalar, whatever `T` is instantiated
  with, so every rule of "Ownership" applies to it unchanged and an instance cannot break what was checked once. Binding
  it, passing it to a `consumes` parameter, returning it or storing it moves it (`E3102` after); a `let` or `mutates`
  parameter of type `T`, a payload of one and a field of a generic type are borrowed when their owner is (`E3900`); `clone()` of a
  `Copyable` one keeps it. A `T` that is only bounded by interfaces cannot be dropped either: where one dies, the
  declaration says `where T implements Droppable` (`E3919`). Maxon copies and drops a `T` without a bound; here each of
  these diagnostics names the bound it needs, and `maxon fix` writes it in the `where` of the function whose body
  needs it, a method's own for a parameter of its type (`E3900`, `E3918`, `E3919`, `E3017`). So a generic container gives its element out with `.clone()` where `T` is `Copyable`, or takes it out of a primitive with `remove` or `pop`
  (see "Primitives"), or moves the field out of an owned value.
- **Discarded results.** A module judges a discard (`E3064`, `E3065`) by the instances it makes, and another may make one
  whose type argument's method prints. So a discarded call of a generic body is judged only where its text shows that it
  does the same at every type argument: a call of no type parameter, a call at written types, a built-in that reads a count,
  lends an element or gives a view, and a generic function or method that does the same at each: one that takes by `let` what
  names a type parameter and whose body makes no value of one, compares none, calls nothing through a bound and calls only such
  functions at one (`Set.count`). A call through a bound, any other call at the body's type parameters and a
  built-in that compares, copies or drops elements get neither code. `lint --fix` deletes a statement of a generic body only
  where nothing in it does anything with a value of a type parameter.
- **Copyable and Droppable.** Two built-in interfaces in the stdlib, with no methods, name capabilities of a type; a
  bound is written like any other (`where T implements Copyable and Droppable`). See "Ownership": Destructors, and "Ownership over `T`" above.
- **Awaitable.** A third built-in interface with no methods, this compiler's own, that a type has by being a promise
  (`Promise with T`, `Promise with (T, E)`) and that nothing else has: no declaration implements it (`E3921`), and a type
  argument that is not a promise is `E3017`. It is a bound on the capability machinery (`Builtins.isCapability`, met at the
  instance by `check.requireConforms`, no conformance table): a method under `where T implements Awaitable` may call an
  `awaitAny` of a slot array of `T` (`check.checkArrayAwaitAnyArgs` takes a type parameter bounded by it as a promise),
  as `Slots.awaitAny()` does.
- **FallibleAwaitable** implies `Awaitable` and requires a promise with an error type, including a promise whose
  work gives no value on success. Both bounds are intrinsic. A source interface that extends either or a type
  that declares it implements either gets `E3921`. Add the bound to the type parameter using `where`.
- **A method's `where`.** A method may bound its type's parameters further: `function peek() returns T where T
  implements Copyable` inside `type Stack uses T` is a method that only a `Stack` of copyable elements has, so one
  container serves both kinds of element. The bound holds in that method's body, and a call checks the receiver's type
  argument against it in the verify stage (`E3017`); the type's own `where` is the one every method has. Other
  methods of the type do not have it: calling `peek` from one of them needs the bound there too. A method with such a
  `where` cannot be the one that implements an interface's method, because the type would implement the interface only
  for some instances (`E3016`).
- **Bounds at the instance.** An instance is judged where it is written or a call infers it, and where a call of a method
  on it is written: each type argument
  must implement each interface its parameter is bounded by, which is a declaration (`type Round implements Shape`)
  and not a structural match, and the error names the declaration to write and the methods missing (`E3017`): the type's
  own where the module that judges it declares the type, and otherwise an extension in that module, or the conformance in
  the module that declares the type or the interface. A declaration that says
  `implements Shape` is checked once, for every method with the signature `Shape` gives (`E3016`), so a bound never fails
  later. Inside another generic, a type parameter meets a bound only if it is declared with it. Bounds belong to
  declarations that another module may still be declaring, so they are checked in the verify stage. A bound's
  method is called through the interface, so the implementing method needs no `export`.
- **Lowering.** An instance is lowered by monomorphization: the checked body is lowered again for each list of
  type arguments with the parameters bound, so a slot is `scalar` or `managed` for the instance's type, `clone()`
  copies that type, and a call through a bound calls the method of the type that stands in. The IR names an
  instance `swap[Count]` (source has no spelling for an instance of a function) or `(Box with String).make`, with `erased` for
  a type argument at a position its function never reads (`(Probe with erased).f`, see "Limits"), and emits it in the unit of each module that needs it, not in the module that declares the generic, so a module's output
  depends only on the module and the declarations of what it imports; calls to the types of other modules are symbolic.
  A module finds its instances itself, from its own functions and through the generics it reaches (`findInstances` in `ir`),
  so a module that needs an instance another one needs lowers and emits it too, and the link keeps the first unit's copy.
  An `if` whose condition is an instance constant of the library (`ast.isInstanceConstant`: `__Builtins.elementsAreBoxed()` and
  `__Builtins.elementsHashAsStorage()`), or `not` of one, runs one arm at every pass of an instance, so the search follows the calls
  of that arm alone and the lowering lowers it alone, both by `ir.takenArm`: the other arm makes no instance there, and what only an
  instance is refused for (`E3906`, say) is not refused for it. The check reads both arms, once, at the function's own type
  parameters, so an error in either is reported whatever the type arguments are. Whatever else judges a function once for all its
  instances reads both arms too: which type parameter positions the function reads, the walks of what it may wait for and of what a
  target lacks, and the search for a constant that depends on itself, which counts what the code names whether or not a run reaches
  it. The code after such an `if`, an `if` on the constant bound to a name or joined by `and` or `or` to another condition, and
  the conditional expression are lowered as any other.
  Instances stay per module, so the duplicates are measured, not removed: `--timings` on a `build` prints `instance copies in the link`, the
  definitions of repeatable code symbols (instances, and the routines made once per unit that need them) that the link met after the first of
  their symbol, and the bytes of their code against the code of every unit; nothing is counted without the flag. On `maxon-bin/` (cache off,
  2026-12-23) it is 8279 copies, 1,592,382 of 20,669,383 bytes (7.7%), which bounds what one instance per project could save of the lower, inline
  and emit time. Reopen the question when the share passes 10%, after running the counter on a project of many modules over the library's
  `Map` (`maxon-bin/` uses its own `IntMap` and `StringMap`); the first thing to try then is that a module skips an instance that a module it names
  already made, which keeps a module's output a function of the module and what it imports.
  The order of a module's instances is the order it followed them in, and modules are lowered in a fixed order, so the same
  unit keeps an instance on every run. A compile that stops short of generate (`check`) still has each module find its
  instances, which is where `E3906` is raised.
- **Interning.** `Box with Count` is one type wherever it is written: an instance's handle is the hash of its origin and
  arguments (`ast.instantiateType`), so every module that needs an instance gets the same type, each holding its own copy
  of the entry, and the order in which modules interned it is never visible in any output. An instance reads the declaration's fields, cases and
  methods and substitutes its arguments.
- **Limits.** A generic type no value of which can exist is `E4014` at its declaration, whatever arguments it names itself
  at, as any type is; one that holds itself with a larger type argument each time is `E3184`. No generic
  function and no method of a generic type is called at type arguments that nest more than 16 levels deep (`E3906`, at the call),
  whether it calls itself with a larger one each time, so that its instances have no end, or the type is written that deep. An
  instance of a generic
  function is keyed by its type arguments at the positions its function reads, and a position it does not read is erased
  (`Builtins.erasedTy`) before the instance is interned, so a chain that grows only a parameter nothing reads is one
  instance and compiles; only growth through a read position has no finite set of instances. The check of the declaring
  module settles which positions a function reads (`check/reads.maxon`, published as `CallFacts.readPositions`), and
  `ast.instanceArgs` is the one place that erases the others, for the instance finder and for the check's walk of waiting alike.
  The reads key instances; whether a need of an erased argument is `E3162` is judged at the instance.
  Position `k` of a function is read when (a) its parameters, result, error or, for a method, receiver mention that type
  parameter; (b) a value of its body, the bodies of its closures included, has a type that mentions it (a node that only names
  a type, the head of a static call, a cast's target, is no value, but the type a `sizeof` or `countof` asks for is read); (c) it calls through a bound on a type that mentions it;
  (d) it calls a built-in, or a function with no body, at type arguments that mention it, or an instance constant that asks about it; or (e) it calls a generic function at
  type arguments that mention it at a position that function reads, or runs a default, of a parameter that such a call leaves
  out, that reads that position. A default reads what the calls it makes read, at the call's type arguments, by (c) to (e)
  (`CallFacts.storedReadPositions`); what its own expressions name stands in its function's declaration, which the function
  reads by (b). In (b), (d) and (e) the message union of a generic type at
  that parameter mentions it to no effect (`readsParam`): a body that names the parameter nowhere else makes each message it
  holds itself, of values that name it neither. The reads are the least fixpoint of (e), so a cycle of
  calls with no direct read reads nothing; a function with no body, and one of the standard library, reads every position. Each module that
  reaches such a function finds the runaway for itself, and the program gets one error, which hangs neither on its modules nor on the
  order of its declarations. The search goes depth first: from the functions with no type parameters in the order of their declared names
  (`Owner.name`), through the calls of each body in the order of the text, following what a call reaches, but no instance twice, before
  the next call. The error is at the first call that it comes to so. A closure's calls are its function's, and a default's those of the call or
  the literal that leaves the argument or the field out. The module decides only between two functions of one name that come to a
  refusal by the same calls. That is
  the recursive call inside the generic whenever the growth is in one call, the case that one error covers however many modules use it.
  A generic that grows more than one type argument has more instances at each depth than at the one before, and the search comes to the
  first call past the depth without making them.
  Every refusal that the search makes is ranked so (`diag.rankedRefusals`): one that the search goes on past, as of a use that gives a
  needed type parameter nothing (`E3162`), is reported with the others that come before the first that ends the search.
  The check of what a message, a factory or a finish may wait for (the bullet "Holders never wait") makes no instance: it takes
  each function called by what it found of it at its own type parameters, so types that grow from call to call set it no
  bound, a wait on another party that lies past the depth is `E3221`, whichever modules the program is split into, and `E3906` is
  left for a program the check refused for nothing else. Types may grow with no call that writes them too: where a conformance
  gives an interface's associated type one built of the type's own arguments (`extension Rep implements Holder with (Rep with (W with
  T))`), a method that an extension of the interface adds and that calls one of the associated type is called on a bigger type each
  time. A call that a function writes, at type arguments that it writes, starts a chain of such types: every call through a bound that
  following it comes to. So does a value that a function puts in an interface, whose methods run where the interface value is called: the
  chain is what following each of those methods comes to. A chain that makes at most 512 different types (`madeTypesBound` in
  `maxon-bin/check/chains.maxon`) is
  followed to its end. One that makes more is `E3930` at the call or the value that starts it, in any function and for every target,
  whether or not a rule about waiting
  holds it or anything calls it, and nothing found along it is reported or published. The error gives the number, the function, and the
  call through a bound that the chain begins with. Each chain is counted once, in the function whose text starts it, by its own types
  alone: two of 300 types each in one function are followed, and a function that calls one with a refused chain is refused for nothing
  that lies on it. A method that a type of the chain declares itself, in place of the extension's, starts a chain of its own by what it
  calls. A type of a chain carries the conformance that the module that wrote it gives it, as an instance does (`maxon-bin/check/conferred.maxon`),
  and one to which two modules on the chain gave conformances that differ counts once for each, since it is two instances with methods
  that may differ. Which chains are refused hangs neither on the order of the declarations nor on their placement in modules that gives
  each type the same conformance: a chain is a set of such pairs that
  only grows as more is known of the functions on it, until it ends or goes past the 512, and a type whose conformance is the one that the
  module being checked would give it is one pair whichever module wrote it. A placement that gives a type two conformances is another program. A function's published facts hold apart what it
  reaches only past a call whose own type arguments are written more than 16 levels deep (`CallFacts.past`). A root with type
  parameters (a message of a generic service, a method of a generic type that meets a requirement) is judged so too, whether or not anything makes its type, sends it or calls it, or the call that nests too deep ever
  runs: none of these excuses a wait within the depth, so deeper nesting may not. A call that it makes there through a bound of its
  own type parameters is one the check cannot see. It is refused for every kind with no policy that it sends there (`E3957`), and of
  several waits that it reaches there the error names the
  first in the order of its calls: what a callee does by itself, and then what the type arguments given to it bring, in the order of
  the callee's calls. A call back into a cycle that the function is in, one that a type argument's method closes too, counts
  after its others. Where the module that refuses knows
  that the wait or the send lies past a call written that deep, the error says so, and names the call where it knows that too; one for a call
  through an interface that the program declares (the bullet "Holders never wait") names the interface alone. The library calls that
  a target cannot run (`E3104`) are looked for past such a call alike, in generic code and in the library's own functions too. The depth itself is refused only where
  the finder builds the call, so a generic that grows its type argument, reaches none of these and is called by nothing is accepted.

### Interface values

An interface is the type of a value as well as a bound: a value of `Shape` holds a value of any type that implements it,
and a call of a method that `Shape` requires runs the method of the type it holds, as in Go. It has Hylo's ownership: the
interface value owns what it holds and moves like a record.

<!-- within:
interface Shape
	function area() returns Count
end 'Shape'

type Square implements Shape
	var side as Count

	static function create(side Count) returns Square
		return Square{side: side}
	end 'create'

	function area() returns Count
		return side
	end 'area'
end 'Square'

...
-->
```maxon fragment
typealias Shapes = Array with Shape

function describe(item Shape) returns Count
	return item.area()
end 'describe'

function main() returns ExitCode
	var shapes = Shapes.create(0)
	shapes.push(Square.create(2))
	let sq = Square.create(3)
	print("{describe(sq)}\n")
	let back = shapes.pop()
	let square = try back as Square otherwise panic("not a square")
	return 0
end 'main'
```

- **Putting a value in one.** A value of a type that implements the interface goes where a value of it is expected (a
  parameter, a field, an element, a `return`, an assignment, a branch) and is put in one there, and so does a cast to
  the interface (`sq as Shape`). Whether the type implements the interface is the conformance seen from the module where
  the value is put in it (see "Extensions"), checked in the verify stage (`E3005` with maxon's wording, `E3941` for two),
  and the interface value keeps that conformance wherever it goes. An interface value is not put in a value of another
  interface, even one it extends (`E3005`; a cast between two is maxon's `E3009`), and a constant of an interface type
  takes an interface that extends `Copyable` (`E3918`).
- **Ownership.** A value that is consumed there (a binding, a `consumes` parameter, a field, a `return`) moves into the
  interface value under the rules of "Ownership", so a borrowed one is `E3900`; a `let` parameter is lent the caller's
  value for the call, in a box in the caller's frame, and the caller keeps it. A function that lends the parameter back
  (`returns borrowed`) writes that box's words to the caller's area, unless it lends by address, and a local that holds
  the result copies them to a box of its own, as for a lent tuple. A `mutates` parameter of an interface type takes only an
  interface value (`E3005`), since the callee could put a value of another type there. Dropping an interface value drops
  what it holds, so the type must be `Droppable` (`E3919`). `clone()` of one is allowed where the interface extends
  `Copyable` (`interface Shape extends Copyable`), which every type that implements it must then be (`E3918`); otherwise
  it is `E3918`, as for any value that cannot be copied. A method that `mutates self` is called through a place the code
  may change, as on a record (`E2013`). Interface values are not compared (`E3005`).
- **Getting the value back.** `x as Square` takes the value out of the interface value `x`, which the cast consumes, when
  it holds a `Square`, or a value that a cast retags as one, and fails with `CastError.otherType` when it holds a value of another type, so a `try` covers it
  (`E3057`), as any operation that can fail. A type that does not implement the interface is `E3009`. **The cast moves the
  value only when it succeeds**: where `x` is a local (`ast.recoveredLocal`), a failed cast leaves the interface value in
  it, so the `otherwise` of `try x as Square otherwise ...` may read it, move it (put it back where it came from) or let it
  die at the end of its scope, and a `try x as Square` that passes the failure on drops it as the failure leaves; after
  the statement, on the path where the cast succeeded, `x` is moved. A cast of any other operand, a call's result or a
  field, drops the interface value where the cast fails, as a failure drops any value in flight computed inside its `try`.
- **Built-in methods.** A table has no code to call for a built-in method, so a value whose requirement a built-in meets
  (an Array's `get`) is put in no interface value (`E9000`): call it on the value, or through a bound of a type parameter.
- **Which interfaces.** One whose requirement names `Self`, or is static, is a bound and nothing else (`E3905`, in the
  verify stage, when every interface has its requirements); one with associated types is a value type with them bound
  (`Seq with Integer`), or bare (`Seq`), a value of any type that implements it whatever that type binds them to, through
  which only a requirement whose signature names none of them is called, and no method an extension of it adds (`E3120`, see "Where it differs from Maxon" in DIFFERENCES.md).
- **Associated types held at an interface.** A value goes in an interface value whose associated type is held at an
  interface it binds otherwise: an `UpBag`, which `implements Bag with (Integer, UpCursor)`, is put in a `Bag with
  (Integer, Cursor with Integer)` where `UpCursor` implements `Cursor with Integer`, as maxon's
  `associated-type-held-at-an-interface` holds it (`ast.widening`). Each type the instance binds is the one the
  conformance binds, or an interface that type implements by the conformance the module sees, widened in turn. A type
  parameter of generic code implements what a bound that the code puts on it says, by the conformance its caller gave, and
  a frozen value what its contents do, where an interface value could own it (`E3197` and `E2015` otherwise, as where one is
  put in it). Each
  requirement takes and throws what it does at the conformance's bindings, and gives the same or, where its result is a
  held associated type itself, a value of the type the conformance binds there, which is put in a value of the interface
  it is held at. The value's table calls, for such a requirement, a stub that calls the conformer's method and puts what
  it gives in a new box with its own type's table (`ast.widenStub`, `ir.lowerAdapterStub`), so each value a held result
  gives is boxed as it comes out, and is no view: the type the conformance binds there must hold only what a box may (see
  "Crossing"). The other requirements are the methods, and a value of the instance
  the conformance binds is boxed with the conformance's own table, with no stub (`tests/ir`). A position that a
  parameter names, a result that names it inside another type, and a result that is lent are not widened, since the
  box of such a value would have to come from the caller or be made of a value that already exists; a value whose type
  is not widened to the instance is `E3005`, `E3127` where the conformance binds an associated type to another type than
  the instance claims there and it is not held at an interface (maxon's words), or `E3126` where a type the conformance binds does not implement the
  interface the instance holds it at, and `E2015` where a requirement names a held position otherwise than as its whole
  result (see "Where it differs from Maxon" in DIFFERENCES.md). A generic's bound is never met by a widening: an instance calls the
  conformer's method directly, which gives the value unboxed.
- **In a generic.** An interface value meets a bound of its own interface (another, even one it extends, is `E3017`), so
  a generic instantiated at one (`twice(a)` with `a` a `Shape` value, `Holder with Shape`) calls through its table where
  the body calls through the bound. A call with a value of the concrete type is an instance of its own, monomorphized as
  any instance is. A parameter written with an interface type is a value of it, whatever the argument: a method and a
  requirement take no type parameters of their own, so one mechanism serves functions, methods and requirements. Where the
  generic code puts a value of its type parameter in an interface value, an instance at an interface value puts the box it
  already is, so it must be of that interface (`E3005`), and a frozen one is only lent (`E3197`).
- **Crossing.** An interface value crosses between threads as the value in its box does: it is frozen, sent in a message
  or a reply, and read by the iterations of a `parallel`. Putting a value in one
  asks what a message's argument asks (`ast.unsendable`, see "Services"), so a value that holds a promise is `E3919`, as
  one that holds a borrow is `E3927`; what the box holds is judged there and never again, and a function value in it
  crosses, which a message can call only through the interface's methods (`E3221`, unless the interface requires service, see
  "Services"). A frozen interface value is read as
  any frozen value is: a call of a method whose receiver is `let` reads the frozen box and writes nothing. An interface
  value that holds a frozen value (see "Immutable values") crosses as the frozen value does, every thread that holds an
  owner reading the same contents. In generic
  code the check cannot see what a type parameter holds, so each instance is judged at its own type arguments where it
  boxes a value of a type that mentions one, or puts a value in an interface value that boxes such a result of its methods
  (`ir.requireBoxCrossing`), as `freeze` is, and refused there as `E3919`, as `E3217` for an OS handle, or as `E3222` for a value that can hold a `Reply`. The message names the
  instance, the type parameter that the refused value holds something of, and the use that binds it to what does not cross by
  writing that type, past each use that passes on a type parameter of the generic code around it (`ir.bindingText`); where the
  generic code writes what does not cross itself, the message says that no type argument helps. What is judged is the type: `Maker with T` whose
  `iterate` gives an `Empty with T`, a type with a `Packet with T` field, is in no `Bag with (Cursor with String)` where `T` is
  a promise, whether or not that `Packet` ever holds one. Bind the type parameter to a type that crosses, or call the method on
  the value itself, with no interface value.

### Tuples

A tuple is a record whose fields are named by their places, `0`, `1` and so on: `(Count, String)` is the instance of the record
`Tuple2` at its two elements, found as a generic instance is (`ast.tupleType`, interned by the element types, so it is one type however it
is written), with a type parameter and a field for each element, and every other fact about it follows from that. It has the layout, the
copy and drop routines and the ownership rules of a record with those fields (`ast.TypeTable.tupleOrigin`; a number of elements no
program uses has no record), and an element is a field: `t.0` borrows it, assigns it where `t` is a `var`, and moves it out where it is
consumed, as a field is moved out of an owned local. `Droppable` and `Copyable` hold of a tuple when they hold of every element.

```maxon
typealias Span = (Count, Count)

typealias Spans = Array with Span

function widen(consumes pair (Count, String)) returns (Count, String)
	return (pair.0, pair.1)
end 'widen'

function main() returns ExitCode
	let (low, high) = widen((1 as Count, "one"))
	var spans = Spans.create(0)
	spans.push((low, high.byteLength()))
	for (a, b) in spans 'each'
		print("{a} {b}\n")
	end 'each'
	return 0
end 'main'
```

- **Syntax.** `(a, b)` has at least two elements, and `(a)` is a parenthesis. A tuple type is a parenthesized list of two or more
  types, in a signature, a field, a cast and the right-hand side of a `typealias`. As a type argument it takes its own parentheses,
  `Array with ((Count, Count))`, since `Array with (Count, Count)` is two arguments (`E2056`), as in Maxon. An element is `.0`,
  `.1` and so on, `t.0.1` reaching into a tuple that holds one. A position follows the `.` wherever a name does, whatever the
  value's type is, and the checker decides: it names an element only of a value whose own type is the tuple, so a position past the
  last element, one of a type parameter (a generic function declares the tuple it is handed, `x (A, B)`, to read its elements), of a
  record or of a number is `E3997`. The parser tells a tuple from a parenthesis, and a tuple
  assignment from an expression that starts with a parenthesis, by looking for a comma inside the parentheses before it parses them
  (`{atTuple}?` and `{atTupleAssignment}?`, predicates of the grammar that `Parser` decides).
- **Typing.** A tuple literal takes the type of its context when that is a tuple of as many elements, and checks each element against
  its own; elsewhere each element has the type it is written with, and a bare number keeps the range it spans, as an element of an array
  literal does, or takes the whole word inside another literal; a `let` of such a tuple is a constant that fits each use, as one of an
  array does (see "Primitives"). A `var` that starts from a tuple of bare numbers is `E2004`. An element
  keeps its own alias, so `(Tally, Tally)` and `(Score, Score)` are two types, and an element is held to its alias's range.
- **Taking a tuple apart.** A destructuring declaration (`let (a, b) = e`, `var (a, b) = e`, `_` for an element it does not name), a tuple
  assignment (`(a, let b) = e`: a name with no keyword is an existing `var`, `let` and `var` declare one, `_` discards) and a `for` over a
  collection whose elements are tuples (`for (a, b) in xs`) are made up by the check of ordinary statements, which it writes into the
  tree (`check/destructure.maxon`, `ast.Typing.expansions`): a `let` that holds the tuple, unless it is a variable, a field or an element at a
  simple index, which is read again for each element; then a `let` or an assignment for each name, whose value is that element read as a
  field. The ranges, the ownership pass and the lowering run those statements as they run any, so a scalar element is copied, a managed
  one is moved out of an owned tuple, and no pass has a rule of its own for tuples. A tuple that is lent rather than owned (an
  element, the variable of a loop that lends it, a part of a borrowed parameter or receiver, the result of a call that
  returns borrowed) gives each name a borrow of its element instead, a `let` that owns nothing and holds what the element
  lies in until its last use (`check.lentLetOwn`): moving one is `E3900` (`.clone()` is the fix), and a `var` takes a
  copy. The names count against the elements: `E2015` for a declaration and `E3005` for an assignment.
- **Casts.** `t as T` between two tuple types has the same number of elements (`E3009` otherwise) and converts each element
  through the one decision of the scalar cast for the two element types (`ast.castForm`): an integer fit, an integer to a float,
  a float fit, an interface box, a handle widening, a recovery, a function-shape rebrand or, for a tuple element, the same walk, with
  the refusals and codes of `element as T`. A tuple literal's elements go through that decision and not `coerce`, and the literal
  is built at the target type. An element that only rebrands is not converted, and a cast whose every element only rebrands gives
  the operand's value, moved, and when any element converts, the cast converts the operand it took: a cast takes its operand at any
  depth and copies nothing, so the source cannot be used after a cast that converts an element (`E3102`) and a borrowed tuple
  cannot be cast (`E3900`), and the fix for both is a copy, `t.clone() as T`. A cast that can fail runs every fit and recovery on
  the whole operand before it converts or moves an element, and a failure leaves an owned local that is the whole operand with its
  value and drops any other operand. A cast between `T` and `frozen with T`, at any depth, is `E3005` with the `freeze` or `thaw` fix.
- **A tuple of lent places is lent.** A function that `returns borrowed (K, V)` may return a tuple written of places it may
  lend (`return (keys.current(), values.current())`, `return (a, b)` of the receiver's fields) and scalars, which a borrow of
  one is: each element is held to the law of a borrowed return (`E3926` for one made in the function, a nested tuple among
  them, and `E3927` for a view), and the tuple holds the borrows of all of them, as a value of a type that holds a borrow
  does: it lives in the caller's scope, cannot be moved, and holds what it borrows until it ends (Hylo's projections
  captured by a tuple). It is
  lowered with no box: the caller passes a frame area laid out as the tuple's box after the arguments (`ir.FrameArea`,
  `ast.lentTupleElements`), the function writes the borrows there, a view's words among them, and returns it, and a call
  through a requirement or an interface's table does the same at the instance it calls. A tuple that lies in `self` and
  that the method lends by address (`ast.lendsByAddress`) is written in no area: the method returns the address of the place
  that holds it, as for any other value, and a requirement met by such a method, but lending no place to be changed, calls it
  through a stub that fills the area. The area is of the call's place in the
  code, so it holds what the last run of that call gave and no more, also where a coroutine runs it, which writes there when it
  finishes. Whatever holds a lent tuple past the expression that gives it
  is a local, and it copies the borrows to an area of its own (`ir.keepLent`): a variable that is given another (`z =
  turned(z)` in a loop) holds them until it is given the next, and what was bound to it before (`let a = try f() otherwise z`)
  keeps what `z` had. A `let` of what a call just wrote in its area reads it there, since that call runs again only once the `let`
  has ended, unless the tuple holds an interface value, which may be the box of a variable of the caller's: then it is copied
  too. An element that `get`, `first`, `last` or `for` lends out of an array or a view, and a match's payload, are read where
  they lie, and the variable of a `for mutates` or of a
  `parallel` loop is the element itself, as a `mutates` match binding is the payload, which a write through it changes. A tuple in a lent tuple, which another call lends (`return (turned(p), n)`), has an area of its own inside the
  caller's (`maxon-bin/ir/lenttuples.maxon`), which the function fills too, at every depth. A view's words in such an area
  are copied again where the function that called returns them, to its own caller's area, so a view among the items, the
  one that a call makes of a whole array it passes (`ast.lendsAsView`) included, is returned where what it borrows was lent
  to that function; a view or an interface value that a function returns by itself is written to the caller's area in the
  same way (`ast.takesResultArea`), but by a function that lends by address (`ast.lendsByAddress`), which returns the
  lender's address. A record literal of lent places is
  not lent: a borrowed record is one a parameter holds.

A value that must be ended in one of several ways (a transaction that commits or rolls back, a socket, a reply token) is
the "Higher RAII" of [Vale's linear types](https://verdagon.dev/blog/higher-raii-uses-linear-types), built here from
two capabilities of a type, `Copyable` and `Droppable`, and from destructors, methods that end a value and may take
arguments and give results. Nothing runs when a value dies (there is no `deinit`): a type that has destructors must have
exactly one of them called on each value, or the value moved on.

```maxon
type Txn
	var id as Count

	static function begin(id Count) returns Txn
		return Txn{id: id}
	end 'begin'

	function commit(destructs self)
		print("commit {id}\n")
	end 'commit'

	function rollback(destructs self)
		print("rollback {id}\n")
	end 'rollback'
end 'Txn'

type Box uses T
	var item as T

	static function of(consumes item T) returns Self
		return Self{item: item}
	end 'of'

	function take(consumes self) returns T
		return self.item
	end 'take'
end 'Box'
```

A `Txn` has no copy and no drop, so every path that makes one ends it with `commit` or `rollback` (forgetting it is
`E3919`, calling both `E3102`). `Box with Txn` has neither either, because its part does not: it is taken apart with
`b.take().commit()`, and `Box with Count` may simply be dropped. `Box` itself is written once.

`Copyable` and `Droppable` are structural: a type never says it has one (`implements Copyable` on a declaration is
`E3921`), it says what removes it. `Copyable` is lost by `is noncopyable`, by a declaration as a `service`, whose value is a state that
stays with its service ("Services"), or by a part that lacks it; a part is a field,
a union payload, an element of an `Array` or a `List`. A `frozen` and a
`SlotKey` have both whatever they hold, so the loss stops there. A generic type is judged per instance (`Box with Socket`
is not `Copyable`, `Box with Count` is), and a type parameter has a capability only by bound; `Copyable` includes
`Droppable`. A type that declares a destructor, a method whose receiver is `destructs self`, loses both, and so does
whatever holds one. A destructor is allowed on a `type` and a `union`, never on an `enum` (`E3920`), and in an interface's
signatures, so generic code can end a `T` through a bound. Calling one moves the receiver in like `consumes self`, and in
the body `self` is owned and its fields may be moved out. It is a mutable owned value too, as maxon's finalizer writes its
receiver until its `destruct self` (specs/linear-types.md): its fields may be assigned and `mutates self` methods called on
it, through its own place, so what a destructor changes is what it ends. A `consumes` parameter is not: it is owned but
read-only, like a `let`, and is moved into a `var` to be changed. Where the body ends, `self` is destroyed: the fields that were
moved out are skipped and the rest are dropped, so each must be `Droppable` (`E3919`), and no obligation remains. `self`
may be passed whole only to another destructor of its type, which ends it there (`rollback` delegating to
`abort(reason: r)`); moving it whole anywhere else is `E3920`. The query is `ast.lacks` (`maxon-bin/ast/lacking.maxon`),
answered once for each generic declaration and capability (`maxon-bin/ast/reaches.maxon`): an instance is answered from its declaration and its
type arguments, so many types that hold each other are checked in time that their declarations bound. What says why asks `ast.lacksCap`,
remembered per checker (`ast.CapSearch`), which names the part that removes the capability so the message
can say where it comes from and how to get it back. What a type's kind and declaration say of a capability, before its parts are
asked, is one table, `ast.ownCap` (`maxon-bin/ast/capabilities.maxon`), which the lowering reads too: every copy it makes is held to
`ast.isCopyable` where it is made (`ir`'s `copyValue`), and one of a type that is not `Copyable` is an internal compiler error that
names the type and the function. Every copy decision goes through it:

- `x.clone()` of a type that is not `Copyable` is `E3918`, and so is a top-level `let` of such a type (a constant is read
  any number of times).
- Built-ins state what they need as a bound on their signature, checked like any other (`E3017`): `thaw` needs a
  `Copyable` content because it copies it, and `array.filled` needs a `Copyable` element, a bound on the method that
  `Array with T` adds to its own parameter. `freeze` needs a `Droppable` content, because the last owner
  drops it.
- **An implicit drop needs `Droppable`.** These drop a value, and each is `E3919` when its type lacks `Droppable`: the end
  of a scope that still holds an owned local, a `consumes` parameter, a `consumes self` or a payload bound by `match
  consumes` (also through a `return`, `break` or `continue` that leaves it, reported at that statement; at the
  declaration for the end of a block); a `consumes _` parameter; an assignment over a variable, field or element that
  holds a value; a discard `_ = e` of a value it makes (a discard of a place drops nothing, and is `E3067`); a temporary that nothing takes (a result passed to a `let` parameter, read through
  as in `make().id`, or left by an expression statement); and a payload that an arm of `match consumes` does not name.
  A temporary whose written value holds nothing to end is dropped whatever its type holds (`check.holdsNothingToEnd`): a
  union case with no payload, a case whose payloads hold nothing to end, a tuple or record literal whose every part does
  so, and a conditional or a match that gives only such values, but for a union with a destructor of its own. Nothing
  changes a temporary (`E2013`), so what is written is what is dropped.
  The ownership pass keeps a stack of the owned locals in scope whose type lacks `Droppable`; a fact about one means it
  holds nothing, so it is checked at the end of its scope and removed there. Where two paths meet, such a local must hold
  nothing on both or neither (a partly moved one is judged by what is left of it), else `E3919` at the move that happened on one path only (or at the declaration of a variable
  assigned on one path only). A path that ends in a trap needs no destructor, and a `while true` loop is left by its `break`s alone, so
  only they reach the code after it. In a generic body a `T` without the bound
  is such a type, so code that lets a `T` die writes `where T implements Droppable`. At a `return`, a `break`, a
  `continue` or a `throw` statement that leaves a local holding such a value, `maxon fix` (kind `ending`) writes the call that ends it before
  the exit, where its type has one way to end it that takes nothing: its one destructor without parameters, its `close`
  where it has other destructors without parameters too (a `TlsStream`'s `closeAfterDraining`), else its one destructor
  without parameters that gives nothing (a `MachinePin`'s `release`, beside the `surrender` that gives its token), or, for a record without
  destructors, that of its one part that cannot be dropped (`h.file.close()`), a destructor that throws
  called `try ... otherwise ignore`. The exit's own line takes the call before it, and the handler of a `try` on one line
  (`otherwise return 1`) becomes a block that ends the value and then leaves, as a single-line if does (`if c then return
  1` becomes `if c 'tEnded'`, the call, the return and `end 'tEnded'`, a block of two statements, which `rewrite
  --single-line-if` does not fold back; the label is numbered apart from the other blocks of its function). A return whose own value reads the local
  (`return exchange(listener)`) takes the value into a local first (`let listenerResult = exchange(listener)`), ends the
  value and returns the local, where the return's line holds nothing but that return and the function does not lend
  its result; any other exit that reads the local has no fix, since the call would end the value that the exit then
  uses. An exit that is a match arm's statement (`ended then return v`) has no fix either, since an arm holds one statement,
  as in maxon: the author sets a result in the arm and leaves after the match, or calls a function that ends the value, as
  `E3919` there says (the spec conversion does the first for a socket's arms, `tools/convert/sockets.maxon`). A function whose locals all have
  `Droppable` does no more than one length check per scope and per join.
- `match consumes x` moves an owned `x` into the match and each arm owns the payload it binds, where a plain `match`
  borrows the payload from `x`, or lends it to be changed with `case(mutates p)`, a marker that a consuming match refuses
  since its arm owns the payload. Lowering moves each payload out of the box with `moveat` and drops the box alone.
- `exchange(place, value: v)` moves `v` into a place (`mutates`) and gives back what was there, so a place that holds a
  value that cannot be dropped can still be replaced. It finds the place first, so what holds it is lent until the swap
  and a `v` that changes that is `E3186`. A foreign library's value that is lent `mutates`, and the `self` of its type, is
  never replaced whole, so it goes to no parameter whose function may do so (`E2013`, LANGUAGE_REFERENCE.md, "Calls,
  Threads and Processes"). What a body does with each `mutates` parameter of a type parameter, its receiver in an
  extension of an interface among them, is found once for a module, going back over the calls from `exchange`
  (`check.decideReplaced`), and published (`ast.CallFacts.lentParams`), where one that is not listed may be replaced; a
  requirement's may be replaced unless its type is the library's, to which each method that meets it is then held at the
  conformance. Which value an argument may be the whole of one function says (`check.wholePlaces`): through a cast that
  changes nothing, a `try` that gives a place, and a call that lends one whose type may be the lender's. A closure of
  generic code is judged at each instance that is lowered (`ir.requireLentStays`). A `foreign pointer` has no worker and
  is under no such rule. `maxon-dev interp` stops at `open`, so no run of it sees a value replaced under a call.
- **Closures.** A closure drops what it owns with its last copy, so a value it owns must be `Droppable` (`E3919`); what it
  borrows it does not drop.
- A message that would have the reader write `.clone()` suggests it only for a type that has `Copyable`; for another it
  names what removes it and says to move the value instead.

### Tables

`Table with (K, T)` is a grow-only array whose elements are named by keys of a type of their own, which the range analysis
proves without a test (`maxon-bin/check/ranges.maxon`). The key `K` is a ranged typealias that implements the built-in `TableKey`
over its whole range, `int(0 to i64.max)` (`typealias NodeKey = int(0 to i64.max) implements TableKey`): a word, up to the
largest length, so every count a push gives is a key. Any other key is `E3005`, so no plain integer indexes a table. A table is an array underneath, the same box and layout. Its operations are `Table.create()`, which makes an empty table
(through a typealias of the instance, as an array's; there is no `create(n)`, since an element a table held from the start
would have a key nobody was given), `count()`, `isEmpty()`, `reserve(n)`, `push(value)`, which gives the key of the element it added,
`get(k)`, which lends the element, `set(k, value: v)`, and `try t.check(k)`, which gives `k` as a key of `t` where it is below
the count and fails with `ArrayError.indexOutOfBounds` otherwise; `for x in t` lends each element as an array's loop does. Nothing
removes an element or shrinks a table, so a key it gave stays one of its keys while the table lives; replacing the table whole
ends them.

`get` and `set` have no checked form and no `try`: a key that the range analysis does not know is one of the table's is
`E3057`, which names `check` as the fix. It knows a key is the table's where the table's `push` gave it, or a
`try t.check(k)` whose handler leaves or falls back to a key of the table, or an `if let` of `t.check(k)`, in the body of a `for` over a run of its keys (below), and in a function whose receiver, parameters and
their fields, to the depth the analysis follows, hold exactly one table of a key parameter's type: the parameter is tied to it, a
precondition `requires k < t.count()` that the function states with no clause of its own and every call proves (`E3976`).
A loop that assigns a `var` key `k` can leave `t` unchanged and still lose the proof that `k` belongs to `t`.
The single scan of the loop body forgets that relation at the top of the loop. After the loop, check the
key with `let valid = try t.check(k) otherwise panic("no key")` and use `t.get(valid)`. Where a missing key is
possible, handle it in the `otherwise` instead of panicking.

A key that a call's own argument gives, `t.get(try t.check(k) otherwise panic("no"))`, is known as one a `let` binds before
the call is, and so is a conditional expression or a `match` of integers written there, by what each of its arms is known to be: the
argument has a place of its own until the statement ends (`check.rangeArgument`), so what the call makes of it, a run
`t.keys(from: a, to: b)` or a `Parent.node(k)` stored in an owner with `Parent` cases `node(key K)` and `root`, is known by it. Each part of a call, a literal or a
conditional expression is judged against the table as the parts before it left it, in the order they are computed: in
`Self{n: replaced(rows), k: rows.push(9), run: rows.keys(), nodes: rows}` the key and the run are those of the table that `replaced`
put in `rows`. A later part that may change the table ends what is known of the key.
A requirement of an interface ties its key parameters from its own parameters in the same way, and a method that meets a
requirement has the requirement's ties alone ("A function may state preconditions"). A message of a service has no tie to a
table of the service's state, which no send can name: it converts such a key with `try self.t.check(k)`.

A run of a table's keys is a `KeyRange with K`, two words, from `start` up to `endExclusive` as maxon's `OpenRange` is (its
fields are the lowering's: only a table makes one, `E3076` otherwise). `t.keys()` is the run from 0 up to the count, `t.keys(from:
a)` the run from `a` up to the count, and `t.keys(from: a, to: b)` the run from `a` up to `b`, which needs `a <= b <= t.count()`
proven where it is made (`E3057`, naming the test that proves it, otherwise; a method chosen by the number of its arguments,
`check.overloadByArgumentCount`). A run is a value a program stores, passes and walks: `for k in r` reads its two ends once
where the loop starts and gives each key from the start up to the end, and holds no borrow of the table, which the run does not
borrow, so the body may push to it (`ir.visitForStmt`). The range analysis follows a run held in a place as the two fields of
that place (`maxon-bin/check/keyranges.maxon`): `keys()` leaves its end at the table's count, and a run between two keys at its end
argument, so the keys of a `for` over the run, or over the call itself, lie below the count wherever the table only grew since
(as a key is), and a run copied to another place takes the same relations. A parameter that is a run of a key's keys is tied
as a key parameter is, by its end: where exactly one table of the key is among the parameters, the function states `requires
r.endExclusive <= t.count()` with no clause of its own, which a call proves of the run it passes, a stored one or `t.keys()`
itself. Where two tables of the key are there, a `requires` clause names the table. A call
that takes the table, or a record that holds it, to change (a `mutates` argument or receiver) keeps what is known of the count
that the table's growth cannot falsify, so a key known before it stays one after it, where the function it calls never replaces
the table: a table shrinks only by being replaced whole. The declare stage infers that of each parameter and receiver taken
`mutates` that holds a table to the depth the analysis follows (`check.inferFlags`, `ParamFlag.keepsTables`,
`FuncFacts.selfKeepsTables`, carried to other modules in the entry, as `diverges` is): the body assigns no place of it that
holds a table, or that a call lends of it at any depth, and gives such a place to no call, written or made by a `for` or an
interpolation, but a table's own methods, a parameter or receiver taken to read, or one so marked, rounds unmarking until none changes, so functions that pass it to each other keep it. What a name of
the body names is what the resolve found where the name alone does not tell (`ast.Resolution.localBinders`): the variable of a
loop that lends it an element, and a local that hides a parameter, another local or a field; and a target of a tuple's
assignment is judged as one of an assignment is. A method called on a table that a
parameter or the receiver holds is named by the type its declaration gives that place (`check.calleeBeforeBodies`), so
`side.extend(to: t)`, which grows the side table and reads `t`, keeps `t`. A call it cannot name before the
bodies are typed (a function value, an interface's method, a method of a generic type), a function with no body
and, in the inference, a place whose type a type parameter decides all count as a replacement, which ends what was
known, as for any place. Where the range analysis follows a change at a call, a field of an instance of a generic record has
the type the instance gives it, through every instance it lies in, so a growth through what such a type lends keeps the keys of
its table; the inference does not
follow a `mutates` parameter of such a type, whose call counts as replacing. A key stored in a record that does not own its
table is not known to be the table's, and is converted with `check`.

The record that holds a Table field **owns** that table (`maxon-bin/check/keyowners.maxon`), at most one table of each key type (a
second is `E3005`), and every key (including a union payload) and run of keys of that type that the record holds anywhere, in its other
fields, in the elements of its tables and in what those hold to any depth, is below the count of its table: a key that an owner of
its key inside it holds is that owner's. A record of type parameters, or an instance of one, owns nothing. The range analysis
proves it at each store into an owner and knows it at each read out of one:

- **A store proves its keys.** An assignment to a part of an owner at any depth (a field, an element lent by a get, under a `try`
  or not, or by a `for mutates` to its variable, a field of that), a built-in that changes a part (a table's `push` and `set`, an array's `push` or `set`, `exchange`) and a literal of
  the owner prove each key and run of keys the stored value holds below the count of the owner's table, at
  or below it in the element a push of the table adds, so an element may name itself: a key that its push or a `check` gave or
  that the relations of the analysis bound, a run whose end is at most the count, a read out of the same owner, and literals,
  union cases and arrays of such parts; a static factory whose body is one return of a record literal (`ast.isLiteralFactory`)
  is read as that literal with the arguments written in. A `let` (never assigned after it is bound) is read as the value it was
  bound to, whose keys, runs and reads count only where each is a `let` or a parameter taken to read, as the analysis knows them at
  the store: `let up = Parent.node(k)` stores as `Parent.node(k)` does while `k` is still the table's. A call of a
  `mutates self` method that lends the part (`t.first().up = Parent.node(k)`) changes the owner before the stored value is
  read, so the key is proven of what the owner holds after it: where the method may replace the table, no key known before
  the call is the table's. A part that holds a key the
  analysis cannot see into, a `var` record or union or an array a function made, is refused (`E3057`, naming `try t.check(k)`). An owner's literal takes a new table, or
  one the analysis knows is empty, and its other fields hold no key yet (`Parent.root`); the keys come with the pushes after it.
- **A read knows its keys.** A key read out of an owner, through fields, a get's lent element, a method that lends a place in
  its receiver and hides no owner of its key (below), a let bound to such a lend, `clone()` or a
  `match` that binds a union's payload, is below the count of the nearest owner's table of its key where the analysis follows the
  owner as a place, so a get by it has no test. What an arm binds is a part of what the `match` is on: the key itself, a run of keys,
  or a record, an array or a union that holds keys (`tied(hop) then use(g.rows.get(hop.to))`). Each arm runs from the subject, so
  nothing that an arm does is a change for another. A `match`, a conditional expression or a `try` that gives a key or a run gives
  one of the table's where each arm that gives a value does, the value after an `otherwise` being one, so a `match` is enough to
  read a stored key:

      let k = match g.up 'up'
          under(row) gives row
          top gives panic("no row above")
      end 'up'
      use(g.rows.get(k))

  An arm that leaves, by `panic`, `throws` or an `otherwise` that returns, breaks or continues, says nothing of the key. What
  replaces the table in an arm that gives, or after the `match`, ends what is known, and so does what replaces it before the
  failure that an `otherwise` takes. A store proves each value of a conditional or a `try` that it is given
  (`o.up = try o.rows.check(k) otherwise root`); a `match` of keys assigned straight to a part of the owner is refused, since what
  its arms bind is gone at the store: bind it to a `let` first.
  A copy holds nothing of the owner, which may change while the copy lives: a key or a
  run read out of one is known only where nothing computed after the copy may replace the table, as an argument of the call made on
  the copy may (`g.ks.clone().get(emptied(g))`), while an argument that only adds to the table leaves it known; a key read
  through the variable of a `for` that walks one (`for link in g.links.clone()`) is known only where the loop's body never replaces
  the table, and one read through a `let` that is lent from a copy, or through a record, an array or a union that an arm binds out
  of one, never is: match on the part itself;
  a run of keys read out of one ends at most at the count, so a `for` over it gives keys of the table.
  For example, an arm that binds `hop` from `g.tie` and reads `g.rows.get(hop.to)` needs the binding from
  `g.tie` itself. Matching on `g.tie.clone()` loses the proof for `hop.to`. If a call such as `grown(g)`
  changes `g` while the arm borrows it (`E3186`), make the call after the match, or bind `let n = grown(g)`
  before the match and use `n` in the arm when the call should run for every case and leaves the choice unchanged.
  An arm that binds the key itself can still use a copy where the table stays the same.
- **A lend may hide the owner.** A call through a requirement, on a value of a type parameter or an interface, hides
  every owner. A method that lends a place, and is no built-in, hides the owners of a key `K` that its receiver's type
  holds inside it (or a type parameter, or an interface value whose requirements lend, that may be one), where one of them
  has a place of the lent type: the method's body says which place it lends, and the analysis does not read it. So does the
  `current()` of a cursor that a `for` walks, and a cursor that the loop makes with `createIterator()` hides
  every owner, whatever it holds: its elements may be of a value made there, so a key read out of one is converted even where the
  collection itself is the owner and the cursor holds a copy of its elements (`let k = try o.nodes.check(link.to) ...`).
  A hidden owner that holds no key of `K` beside its table does not shield the ones that the code names: the receiver's own
  table is replaced through its lend only where the receiver holds no keys of it elsewhere either.
  Through such a call a store of a value that holds a key of `K` is refused (`E3057`), whatever the key, and so is a
  replacement of a table of `K` where such an owner holds keys of it elsewhere. A key of `K` read through it is not known
  to be any table's. Store the key through the owner by name (`w.owner.kids.push(k)`), in a method of the holder whose key
  parameter is tied to the table, or through a requirement that the owner meets with `try self.t.check(k)`. A store of a
  value that holds no key (`Parent.root`, an empty array) is as it is anywhere. In generic code a store of a value of a type
  parameter (`exchange(s.slot(), value: v)`) is judged where the code runs with a type that holds a key, by the type the
  receiver has there (`ir.requireGenericStores`).
- **A call is given a part to change only where it stores no key there.** The declare stage infers of each parameter taken
  `mutates` and each receiver taken `mutates` whose type names a key whether the body may store a key in it, by any
  path, as it infers whether it keeps its tables (`check.inferFlags`, `ParamFlag.storesNoKeys`, `FuncFacts.selfStoresNoKeys`,
  carried to other modules in the entry): a call that gives such a parameter or receiver a part of an owner that holds keys of
  its table is refused (`E3057`, naming the owner, whose own stores are proven), so a function that changes only what holds no
  key is given the part and one that may store a key is given the owner. A function of no body but a built-in, a call it cannot
  name, a parameter of a generic type and a function value count as storing.
- **The owner is replaced whole.** Assigning its table alone, or giving the table, or what a method lends of the table's type, to a
  call that may replace it, is refused where the owner holds keys of it elsewhere (`E3057`): the keys would name elements of
  a table it no longer holds. A key of another owner value converts with `try t.check(k)`.

A program that holds no table pays nothing for these rules. The resolve notes whether a module writes a type of tables (`Table`,
`SideTable`, `KeyRange` or `TableKey`, `ast.ModuleNaming.namesTables`), and the order marks each module that does or that names
such a module, directly or through others (`driver.tablesReached`): a type that holds a table is written by a marked module, so
an unmarked one meets none, and its check skips the two inferences of the declare and the range analysis's judgements of keys
(`check.Checker.tables`), which would find nothing there. A module that names another's owner without writing a table type
itself is marked through that module (`tests/modules/a-part-of-an-owner-of-another-module-s-table-is-not-given-to-a-function-that-may-store-a-key-in-it`).

A side table, `SideTable with (K, V)`, holds a value for each key of the table it shadows: `t.side(value)` makes one with an
element for each of `t`'s keys, each a copy of `value` (`V` is `Copyable`), and `s.extend(to: t)` grows it to `t`'s count after `t`
grew, each new element a copy of the value it was made with; `count()`, `get(k)`, which lends the element, and `set(k, value: v)`
are its other operations, and nothing shrinks it. It is an array underneath whose first element is that value and whose element of
key `k` is at `k + 1` (`ir.lowerTableSide`). `get` and `set` have no checked form: the range analysis knows the side table's count
is at least its table's after `side()` made it and after `extend(to:)` grew it (`maxon-bin/check/keyranges.maxon`), a fact that the
table's growth ends, as a push moves its count past the side table's, so a key of the table is below the side table's count there
(`E3057`, naming `extend`, otherwise). A side table parameter is tied to the one table of its key among the parameters as a key
is, by `requires s.count() >= t.count()`, which each call proves. A `for` does not walk a side table (`E3005`): it walks the
table's keys and reads the side table by each. `side` and `extend` are methods of a built-in generic type with a type parameter of
their own, `V` and the table's element, which a call infers from its arguments (`maxon-bin/ast/builtins_functions.tsv`, `generic=` on a method
row).

A union with cases `root` and `node(key K)` takes the bytes of `K` where they have a pattern that no key has, which stands
for `root`, and `node(k)` is `k` itself (see "The IR", `ast.UnionForm`). No union whose cases each carry at most one number,
one of them at least, is in a box where it is held, whatever its count of cases: it is its one number where that number's
bytes have a pattern for each case without a payload, by its bounds over every target; otherwise, where no number takes
more than 4 bytes, the index of its case and then the number, at one offset for every case, in twice the bytes of the widest
of them; and otherwise two words, the number and then the index of its case, as a `String`'s two words that own nothing. So
making one allocates nothing. A record of fields held in one word and other scalars is held in place; a record or a tuple
with a field of two words is a box, as one with a `String` is. A `match` tests the case by one compare (the fold turns
`(cmp.eq (cmp.eq x y) 0)` into `cmp.ne x y`). Taking it out
of a lent field copies it with `.clone()`, which allocates nothing.

### Extensions

<!-- within:
interface Sizer
	function raise(mutates self, by Count)
end 'Sizer'

type Meter
	var level as Count
end 'Meter'

...
-->
```maxon fragment
extension Meter implements Sizer
	function raise(mutates self, by Count)
		level = try level + by otherwise panic("overflow")
	end 'raise'
end 'Meter'

extension int
	function doubled() returns FullRangeInt
		let value = try self as FullRangeInt otherwise panic("out of range")
		return try value * 2 otherwise panic("overflow")
	end 'doubled'
end 'int'
```

### Single precision

`typealias Sample = float32(0.0 to 1.0)` declares a float of IEEE-754's binary32 ("Single Precision" in
LANGUAGE_REFERENCE.md), and `FullRangeFloat32` (`float32(f32.min to f32.max)`) is built in. `float32` is no reserved word:
it is a type where a range or a type stands, and a type, an enum, a union, an interface or a typealias of the program's of
that name takes its place (`ast.Primitive.yieldsToDeclaration`).

- **A declaration.** The bounds are those of `float`. The type keeps its ends moved inward to float32 values, the first at
  or above the written lower end and the last at or below the upper one (`ast/floatends.maxon`), and every message spells
  those. A range with no float32 between its ends is `E3005`.
- **A constant** that a float32 place takes is rounded once, from the number written, to nearest with ties to even; what is
  computed of constants alone is a double, then rounded. A literal that rounds past `f32.max` is `E3005`.
- **Operations.** Two float32 give `FullRangeFloat32`; two different aliases are `E3005`, as for `float`. A float32 beside
  a `float`, in an operator, a comparison, `min`, `max` or a join, and a value of one precision where the other is declared,
  is `E3005`: `as` converts. An integer beside a float32 converts by one rounding. A float32 becomes an integer by `trunc`
  and the roundings alone (`E3009` otherwise). `sqrt`, `abs`, `floor`, `ceil`, `trunc`, `round`, `min` and `max` keep the
  precision. `Math` is of `float`.
- **Conversions** round, then check the range, and fail with `overflow`. A range whose ends are `-f32.max` and `f32.max`
  holds NaN and the infinities, and no conversion into it fails.
- **A family of its own** for extensions, text and hashing: `extension float32`, `float32.fromString`, and a text that is
  the shortest decimal that reads back as the same float32.
- **Storage.** 4 bytes at a multiple of 4. A float32 range that implements `CFloat` crosses to C as `float` (see the
  foreign functions of LANGUAGE_REFERENCE.md).
- **Code.** Each operation is the target's single-precision one (SSE's `addss` and its kin, A64's S registers, wasm's
  `f32`), and no two are fused. A float32 in a register or a generic word is its 32 bits with zeros above them.

An `extension` adds the methods it declares, and the interfaces it `implements`, to the type it names: a `type`, an `enum`
or a `union` of any module (`extension shapes.Counter`), the built-in `Array` and `List`, `String`, `bool`, `int`,
which stands for every integer type (`self` has the type of the receiver), `float`, which stands for every float type of 64
bits (`self` is a `FullRangeFloat`), as maxon's `PrimitiveExtensions.maxon` extends them, and `float32`, which stands for
every float32 type (`self` is a `FullRangeFloat32`). The end label is the extended type's name.
The target is `int` or a name, with its module in front where another module declares the type, and takes no `with`: an extension of a
generic type extends every instance of it (`extension Array`), and a `where` limits its methods to the instances whose type arguments
meet it. A `with`, an `int(...)` range, a tuple, a function type or `Self` after `extension` is a syntax error, as any other word there.
Inside, `self` and the bare names of the type's fields and type parameters mean what they do in its body, and `Self` is
the type. As in Swift, an extension of any of these may add static members: a `static function`, and a `static let`, which is
a constant of the type as one its body declares is (see "Default parameter values, static fields, default throws and
fallthrough"), read as `Type.name` (`int.answer`, `float.fromString(text)`, `String.greeting`, or through a typealias of an
integer or a float, `Port.answer`) and as `name` inside the extension. Every member of an extension of `int`, a method, a conformance's
witness or a static function, is generic over `Self`, a type parameter bounded by the integers alone, as is a static function
of `float` or `bool` over its family: a call through the family's name binds it to the family's full type (`int.parse(text)`
returns an `int(i64.min to i64.max)`), one through a typealias binds it to the alias (`Port.parse(text)` returns a `Port`),
a call on a value binds it to the type of the value (`port.itself()` is a `Port`, and `big.equals(u64.max)` takes a value of
`big`'s own type, which may go past i64.max), a conformance's witness binds it to the type that conforms, and a call through
a type parameter bounded by an interface that the family implements binds it to the argument; each with an instance of its
own, made where it is called and never otherwise (see "Generics"). A constant receiver (`5.doubled()`) binds it to the
family's own `int(i64.min to i64.max)`, as it binds the `Self` of a method that an extension of an interface adds
(`(-1).atLeast(1)`). `other Self` takes the receiver's type, and `returns Self` gives it back. A requirement that
writes an integer type (`function f(other Count)`) is met by a witness that takes or gives `Self` at that type alone: the
`implements` is accepted where some integer type meets each requirement, and an integer type that does not (`Score`, for
`f(other Self)` against `f(other Count)`) is refused where it is bound to the interface or put in a value of it (`E3017`,
`E3005`). A member read without a call (`big.pos`) is a method value, which is unsupported as a type's own is (`E9000`). The body is
checked once, against the family alone. For an integer `Self` it may compare one with another or with an integer constant
(the comparison of a value of the instance's own type outside the extension, read in the word it is read in there, so `self > 0`
is true for the largest `u64`, `self > -1` of a `bits(64)` reads the pattern as a signed word, and a constant outside the
instance's range answers as the comparison fixes it; a `requires` clause compares one as well), `match` on one (each
pattern is such a comparison with its constant, a range pattern open at one end ending at the instance's own bound, and a
pattern that the instance's
range does not hold matching nothing), count a range with one as a bound (`for i in 0 upto self`, `parallel i in self to other`: the
variable is a value of the instance's own type, the other bound is another `Self` or a constant, and a constant that the instance's
range does not hold is cut to what it holds, so a loop below the lowest value starts at it and one above the highest value
ends there), write one in a string interpolation (formatted by the
instance's type), pass it, return it and call the family's methods on it, and convert into it and out of it with `as`:
`return try value as Self otherwise throw ParseError.outOfRange` checks the value against the range of the instance (a
constant too, `7 as Self`), `try self as FullRangeInt otherwise ...` checks it against another range, and `self as Word64`
keeps its 64 bits and never fails. The range analysis takes a conversion into or out of `Self` as one that can fail on
both sides, so it is written with `try`, and at an instance it fails where a conversion of that type does outside the extension: into
a `bits(64)` it keeps the bits and never fails (`try c as Self` of `-1` is `u64.max`), and out of one it reinterprets them as a
signed word where the target holds every signed word (`try self as FullRangeInt` of `u64.max` is `-1`); a float converts from any number. Arithmetic, bitwise and shift operators and
negation on a `Self` are `E2004` (`Cannot operate on Self and int`), whose message says to convert first, and so is such an operation
on the variable of a range over one; a bound of another integer type beside a `Self` is refused, as a comparison with one is. A `Self` put where one integer
type is expected (an argument, an assignment, a return, a field, an element, a bound of a range value) is `E3005`, whose message says to convert the value first with `try <value> as <type> otherwise ...`.
`Self.name(...)` and a bare `name(...)` call another static function of the extension on the same `Self`. A static let is one constant for the family, so one whose type is the family's own
(`static let zero = 0.0 as Self`) is `E2015` when read through a typealias, which says to read it on the family and convert.
A static let of a generic type, in its body or in an extension of it, is one for each instance where its value names the
type's parameters or `Self` (see "Default parameter values, static fields, default throws and fallthrough"). One in an
extension of an interface is `E2015`: there would have to be one for each type that implements the interface, so it is a
static function there. An extension declares no field or destructor. What the compiler reads of a type from its
declaration alone no extension adds, in the type's module or another (`E3994`, at the extension's member or its
`implements`): to a `service`, a message (an `export` or `public` instance method with no type parameters of its own), a
static function that returns the service, or a method named `finish`; to any type, a conformance to an interface of the
library's `services` module (`Ends`, `BacklogPolicy`, `CoalescingPolicy`, `SheddingPolicy`, `StopPolicy`) or to an
interface that extends one, or a method that meets a requirement of such an interface that the type's declaration
implements (a policy's `admit`, `shed` or `atStop`); and an extension of such an interface, which adds its methods to every type that
implements it, adds no method that meets one of its requirements (`extension Ends` with a `finish`), which is declared in
each type that implements the interface instead. A service's messages, factories and finish, how
it ends, and how a policy treats a message are read from the declaration, and the compiler runs those methods whatever the
code that uses the type sees, so they are declared there: a requirement of such an interface is met by a method of the type's
declaration alone, and a type whose declaration lacks it is `E3016` whatever an extension of it or of another of its
interfaces adds. An `implements Ends` that an extension of a type which is no service writes, or one of an interface that
extends `Ends`, is `E3998` in place of `E3994`, since no declaration of that type could write it either ("Stops"). An
extension of a service may add a method that is not exported, a
method with type parameters of its own, a static function that returns another type and a typealias, and an extension of
any type a conformance to any other interface. Its typealiases are scoped as its methods are (see "Typealiases of an extension" under "Generics"). A method of an extension is called as one of
the type's. A field, case, instance method, static function, static let or nested typealias must have a name of its
own. A second declaration of the name is `E3006` (`E3061` for two typealiases). This holds across files and between
the body and an extension in any module, and between extensions of one module. A name the compiler reserves for the
type takes precedence over a written member, the body over an extension, and otherwise the earlier declaration wins.
A type declared twice is one `E3006`, at its second declaration, and its
members are not reported again.

An extension's declarations belong to the module that writes it, never to the extended type's module, so each module's
stages stay independent. A module of a program that writes a member which a module of the library declares, by an extension, or on one of its types where an extension of that module gives a conformance
(`arr.sort()`, `5.hash()`, `m.contains(k)`: its resolve reads the names of those methods), names each library module that declares one from there on, so the extensions of `Array`, `String`
and the integers are the program's without naming anything of the library, and a module pays for the library modules whose members it writes and for no other. A method is named by its name after any receiver; a static member of a type that another module declares only after a name of that type (`Array.ofCount(n)` names the modules that give `Array` a static `ofCount`; a qualified name, `lib.Peer`, is a name of the type it finds, and a typealias is a name of the type each target along its chain names, so `ByteArray.create(0)` names the modules that give `Array` a static `create`), or after a receiver the resolve cannot tell is a value or such a type (`Self`, a type parameter, a name qualified by a type, a typealias whose target is one of them), which takes every static member of the name; and a static member of a type that its own module declares is named by the type's name, which names the module (`ast.memberReach`, the rule the library's scan goes by too). A method of a type of a module whose extensions give no conformance names nothing: a value of that type comes from a declaration that names its module, which the module that writes the method reaches through it, and what an extension of that module adds is seen through that reach.

An extension is at home where its module declares the type or the interface it extends, or an interface it says the type
implements. One at home is seen, with the conformances it declares, in every module that reaches its module: that names
it, or names one that reaches it. Any other is seen from the module that writes it and from the modules that name it (the
ones its resolve recorded as dependencies). The standard library sees none. A call `x.m()` finds the type's own method, then the methods that the extensions seen
from the module of the call add. Two of those that add one name are ambiguous, `E3942` at the call, whichever module
they are in: no order of search chooses, and since a call cannot name a method through its module, one of them has to be
removed or renamed. A static function and a static let of one name that the extensions of two modules add are ambiguous too,
`E3942` at a call of the function or a read of the static let. A method has its own visibility (`export`, `public`, or its module's only); a modifier on the block
(`export extension`) is accepted and has no meaning. A method whose visibility does not reach the module of the call is
no candidate beside one that does, there or among the methods that extensions of interfaces add, and the call is refused
as hidden, `E3008`, only where such a method alone has the name. A method that an extension adds to a type of another module has a
link name of its own module (see "Link names" in COMPILER.md), so two modules may add one name to a type.

A type implements an interface where a declaration that says so is seen: its own body, seen wherever the type is, or an
extension seen as above. A bound (`where T implements I`) is met by the conformance seen from the module that makes the
call, which instantiates the generic, and that conformance travels with the instance: the methods that meet the bound
are the ones the module of the conformance sees, and a generic that passes its `T` on to another passes the
conformance it was given, not one its own module sees. So a module may give a generic of a module that cannot see its
extension the type that the extension makes conform. Two conformances of one type to one interface seen at one place
are `E3941`: at an extension whose module sees another (the type's body among them), at the second of two extensions of
one module that say it, and at a call that instantiates a generic where the module sees two. As in Hylo, a module gives a
conformance to other modules only if it declares the type or the interface, and a module that receives one need not name
it: one of a type of another module to an
interface of another module (an orphan) holds in the module that writes it alone, so it cannot change what a type means
to an interface where neither is its own. A built-in type and a built-in interface are declared by no module of the
program, so a conformance of one to the other never leaves its module. Two bounds of one type parameter that both
extend one interface, met by conformances of two modules, are `E3941` at the call that instantiates the generic, since
each module sees its own methods for the interface they share. A type that two modules give conformances to interfaces that extend one
interface at two bindings (`Left with String`, `Right with Integer`, both reaching `Base`) is no refusal where a third module sees
both, since each conformance carries its own module's methods and a bound or a value that names one binding of `Base` is met by the
conformance that has it; a module whose own extension meets the other, by naming its module, reaches `Base` at two bindings and is
`E3995` at that extension. Where the third module names no binding, no order of modules chooses one: a value put in an
interface instance that two bindings both widen to (`t as Base with Shape`), a bare `t as Base` and a method that an
extension of `Base` adds, called on the concrete type (`t.again()`), are `E3941` at the site, which says to name one
(`(t as Base with Integer).again()`); a call whose type argument two bindings leave open is `E3179`; a bound that names
neither is `E3133` naming each binding; a typealias that extensions of two interfaces declare for the type, which two bindings give two types, is `E3941` at its use; and the region bounds of an extension of the interface are judged at each binding the module sees, and at each call of its methods, through a bound or an interface value too, at the binding the receiver gives (`E3215` at the call). The call that a `for` or an interpolation makes is judged as one written out is, and a method is held to the bounds of the typealiases it names and of the added methods it calls as well as its own. A bound that a module has reported at the conformer is not reported again at a call on it. An extension's conformance that has a `where` gives a binding only where its type arguments meet it. An instance is its generic, its type arguments and the module of each conformance
it was given: two modules that instantiate one generic at one type with conformances of their own get an instance
each, with a link name each (see "Link names" in COMPILER.md), and with one conformance they share it. A conformance of a
generic type carries the conformances of its type arguments that its methods need, as Swift's witness tables and Go's
dictionaries do: one for each bound that the type's declaration puts on its parameters and each condition of the
extension that says it (`extension Box implements Labeled where Item implements Namer`), decided where the conformance
itself is, from the module that binds the type argument. A method that meets the conformance, wherever a call through a
bound or a table reaches it, meets those bounds by what it carries, so `Box with Meter` given to a generic of a module
that sees no conformance of `Meter` to `Namer` calls the methods of the one its binder saw, and a nested conditional
conformance (`Array with Box with Meter`) carries one inside the other. Whether the type arguments meet the conditions of a
conformance is decided there alone: what the conformance runs, for a call through a bound, a table or the walk of what may wait,
is read off its declaration at the parameters of the type (`ast.conformerArgs`), since the module that declares it sees no
extension of a module above it. The conformance of a type that such a declaration writes was decided by its module in turn. The
walk of what may wait takes it from there, as the instance does, and carries it with each part of the type (`maxon-bin/check/conferred.maxon`): the
module being checked may see none, or another. Where no one conformance is known, a call through it is one the check cannot see. The check holds each of those
bounds where the conformance is decided, `E3017` where that module sees no declaration that meets it, so where a later call is written never
changes whether the program compiles: a type argument that names a type parameter of the code meets them by its bounds
there, and a conformance of an instance that a module did not write (`maker.made()` gives a `Box with Meter`) is decided
by the module that binds it to the bound. A call of a method on an instance of a generic type (`maker.made().label()`, a
`for` over one, an interpolation of one, its `==`) runs the method's instance with a conformance for each bound of the
type's declaration, decided where the call is written: in a module that sees no conformance of `Meter` to `Namer` it is
`E3017` at the call, in a generic body whether anything calls it or not. The methods of a generic backlog policy are
given the conformances of the module of the service whose message names the policy, which bound it, whatever module
sends the message. A method that an extension adds under a `where` meets a requirement of a
conditional conformance only where the conformance's conditions, or the declaration of the type parameter, give each of
its bounds (the parameter an interface's extension bounds is the one the conformance binds the associated type to), and
otherwise the conformance is `E3016`, since an instance that meets the conditions would have no such method. So
it is where the method is one that an extension of an interface adds and the type implements that interface under a condition that
the conformance does not give (`check.conditionsLacked`): `extension Fin implements Tap` beside `extension Fin implements Holder
with (T) where T implements Mark`, where an extension of `Holder` adds what `Tap` requires. A type may
implement an interface by several declarations, of interfaces that extend it (`implements Near` and `implements Next`), at one
binding. It has the methods by each, so the conformance gives the conditions of one of them, and a use of the interface is met by
one whose conditions the type arguments meet, or the bounds of the code where they are type parameters
(`ast.conformanceSourceAsking`): the order of the declarations decides nothing. Where the
conformance binds the associated type to a type of its own choosing (`implements Holder with shapes.Meter`), the bound is
met by the conformance the module of the conformance sees, `E3017` there where it sees none, and every call of the method
uses that one.

A built-in method meets a requirement only where every instance of the type that the conformance holds for could call it
directly from the module that declares the conformance, since a call through a bound is checked against the requirement
alone. One whose row bounds the type's parameters (`Promise`'s `cancel`, `Array`'s `clear`) meets one only where the
conformance's conditions give those bounds (`extension Promise implements Stops where T implements Droppable, E implements
Droppable`), as a library method whose `where` bounds them does (`Slots`' `awaitAny`), else `E3016`, whose message names
the `where` to declare (`conditionsImply`). One that the checker judges where it is called, on its element or its
arguments (`awaitAny`, for an array of promises alone, and the word reads and writes, for a byte array alone), and one
whose precondition nothing at run time tests (a `Table`'s and a `SideTable`'s `get` and `set`, whose key only the
analysis of a direct call proves, and which have no checked form) (the generated `intrinsicJudgedAtCall`, from the
facts `checked`, `constant=`, `needsAvx2`, `on=`, `runtimeOnly` and `atCall`, and from a row that requires something,
throws nothing and is no other row's twin), is `E3016` whatever the conditions, whose message says to wrap the type in one of the program's own whose
method calls it (`refusesUnjudgedWitness`). `ForeignPointer.constant`, whose number is written in the source, meets no
requirement either (`E3992`). Outside the library tiers a raw member that meets one is
`E3185` at the conformance, in the words of its call (`rawDoorOf` decides it, for the call too). A hidden one does not
exist outside the library tiers: a call of it is a call of a member the type lacks, and it meets no requirement
(`ast.methodConcealed`). The built-in elementwise methods (`equals`, `contains`, `containsSequence`) compare the elements by their own
`equals`, so one meets a requirement only where the conformance's conditions give the elements the bounds of the
library's method of its name (`extension Array implements Equatable where Element implements Equatable`), else `E3016`.

A capability is judged on the value, never taken from a conformance. A type argument that must implement an interface
that extends `Copyable` or `Droppable` has that capability itself, judged on its own parts (a field with a destructor,
the owner of a service, a promise whose result or error cannot be dropped, a `noncopyable` type) whatever conditional
conformance says its type implements the interface, `E3017` where it lacks it, with the capability's text; a frozen
value has both. Each capability in a conformance's `where` (`extension Box implements Named where T implements
Copyable`) is held by the instance that uses the conformance, at a bound, an interface value and a widened value alike
(`E3017`), and a method added under a capability bound meets a requirement only where the conformance's conditions or
the type parameter's declaration give that capability, `Copyable` giving `Droppable` (else `E3016`).

Inside a type's methods, and in an extension's, a bare call `helper(...)` names the method `helper` of the enclosing type, as
a bare field name names a field: an instance method is called on `self`, a static one on the type, and either outranks a
function of the same name, but for a member of a library type that a program cannot name (below). A static method has no
`self`, so a bare call of an instance method in it, and a call of one by its type's name with no argument (`Counter.bump()`), is `E3193`; with arguments, the first is the value it is called on,
of that type, and the rest are the method's (`Counter.bump(c, by: 1)` is `c.bump(1)`), as in maxon. A static function of a record that returns the record
may give a field that has no default with `self.field = value`, as in maxon, and leave it out of the `Self{}` it returns: the field is a variable of the
function that no statement declares, which every such assignment writes and each `Self{}` of the function that omits the field reads, and the ownership
pass holds it as a variable declared with no value, so a literal that an assignment does not reach on every path is `E3086`. A field that owns heap is
refused (`E2015`), as maxon refuses it. A local variable of that name comes first, and a closure or a behaviour inside the
method does not see the method. A bare field name in a closure inside an instance method is `self.field`, as in maxon: the
closure captures the receiver as it does for `self.field` written out, and the name reads the field of what it captured
(`NameInfo.selfFieldName` with the closure's local as its holder).

Every spelling of a member of the extended type names the same member and is refused by that member's visibility, with the
code its explicit spelling gets. In an extension written outside the type's directory a bare name that is a member of the
type names it whether or not the module may, and a hidden one is refused, never skipped for a declaration of the
module's own of that name: an unmarked field is `E3014` by its bare name, in a closure, as `self.field = value` of a static
function, in a raw value, and as a field that a `Self{...}` literal gives (`checkedReadMember`, `nameField`); an unmarked
static let or typealias of the type, declared in its body or in an extension in the type's directory, is `E3008`, as
`Self.limit` is, and an exported one is read. A typealias is refused so wherever its name is written, as the head of a
static call, of a case or of a `from` literal (`Counts.create(0)`, `Packet.data(3)`, `Counts from [1]`) as in a type (`typeNamed`,
`applyTypeArgs`). Such a member outranks a declaration of the extension's own module of its name,
exported or not, and the refusal says which declaration it outranks: rename that one, or write it with its module's name
(`app.limit`). A literal in such an extension may give only the fields its module may name.

A member of a library type that a program cannot name does not exist for the program (`ast.isConcealed`), so no lookup of the
program's finds it (`ast.methodLookup`, `ast.fieldNamed`, `ast.seenDecl`) and it outranks nothing: a bare name in a program's
extension of the type is then the program's own function, `let` or type, a method that an extension of an interface adds is
found on a value of the type, and an extension may add a method, a static or a typealias of the name. A program's method and
the library's of one name on one type are two functions with two link names, since an extension's method is named by the module
that writes it (`ast.funcLinkNameIn`). A lookup is made as code of one module, the call's or, for what a conformance is met
by, the conformance's (`ir.witnessFor`), so the library's calls, conformances, interpolations and comparisons run the library's
method whatever a program declares, and a conformance that a program declares is met by what the program sees: a hidden method
of the library meets none (`E3016`, whose message says of a missing method that the type has one of the name which its module
does not export). A built-in method that runs a method of the library in its place (`==` of an array whose
elements it does not compare itself, an `async` call of a built-in) runs the library's alone (`ast.MethodAsker`).

An extension of a built-in generic type names its parameters as the built-in table does: `Element` for `Array` and
`FixedArray`, as maxon's library does. An extension of a typealias is `E2015`, one of an unknown name is `E3011`. A bare
name in a program's extension that nothing of the program declares may be a `public` typealias that an extension of the
library declares for the same type (`ElementArray` in an `extension Array`, which `collections/array` declares), as in maxon.

<!-- within:
typealias Score = int(0 to 1000)

interface Valued
	function value() returns Score
end 'Valued'

interface Sizer
	function size() returns ExitCode
end 'Sizer'

type Box uses Item
	var item as Item
end 'Box'

...
-->
```maxon fragment
extension Valued
	function doubled() returns Score
		return try self.value() * 2 otherwise 0
	end 'doubled'
end 'Valued'

extension Box where Item implements Sizer
	function total() returns ExitCode
		return item.size()
	end 'total'
end 'Box'
```

An extension of an interface (`extension Valued`) adds its methods to every type that implements the interface where the
extension is seen, an enum and a union among them, to a type parameter bounded by it and to a value of it. As in Hylo and Swift, each method is generic over
the type that implements the interface, which is `Self` inside, and over the interface's associated types, which are the
conformer's bindings (`Element` in `extension Holder` of `interface Holder uses Element`), and then over the type parameters
it declares itself, which a call infers. Its body is checked once,
against the interface: it calls what the interface requires and what extensions of it add, on `self` or bare, and names
no field of a conformer (`E2004`). It is no requirement, and a call of it is resolved where it is written: on a value whose
type is known the type's own method comes first, then those its extensions add, then those that extensions of the
interfaces it implements add, so a conformer's own method of the name wins there, while a call through a bound, on an
interface value or inside the extension runs the extension's. A method of an extension of an interface outranks one of an
interface it extends; two that neither outranks are `E3942`, as two extensions of a type are. On an interface value the
method is lent the box: its instance at the interface's type reaches the requirements through the table. A type that has
no method of a requirement's name meets the requirement with a method that an extension of an interface it implements
adds (`extension Forward` adds `back`, which `interface Both extends Forward` requires), in a table too. Its instances are
named by the extension's module and the interface (see "Link names" in COMPILER.md). An extension of an interface declares no
conformance and no static member (`E2015`). `for item in self` in it walks the conformer through the iteration protocol
of the interface's bounds (see "Iteration" under "Primitives"): `createIterator()` of `Iterable`, and `current()` and
`advance()` of the bound that the interface's `where` gives its iterator, checked once and lowered for each instance.

A `where` on an extension is the `where` of each method it declares, before the method's own: the methods are those of the
instances, or of the conformers, whose type arguments meet it, and the bound holds in their bodies. A call on a value
that does not meet it is maxon's `E4006`, in the verify stage: `Type 'Box' has no field named 'total' ('total' is
available as a conditional extension where Item implements Sizer, but 'Plain' does not implement 'Sizer')`. A `where` that
names no type parameter of the extended declaration is `E2015`.

**Conditional conformance.** An extension that says `implements` and has a `where` declares a conformance that holds at the
instances whose type arguments meet the `where`, in any code, a program's as the library's:

<!-- within:
type Pair uses A
	var first as A
	var second as A
end 'Pair'

...
-->
```maxon fragment
extension Pair implements Hashable, Equatable where A implements Hashable and Equatable
	public function hash() returns HashValue
		var hasher = Hasher.create()
		hasher.combine(first.hash() as HashDigest)
		hasher.combine(second.hash() as HashDigest)
		return hasher.finalize()
	end 'hash'

	public function equals(other Self) returns bool
		return first == other.first and second == other.second
	end 'equals'
end 'Pair'
```

makes `Pair with Count` a `Map` key and an argument where `T implements Equatable` is asked, and leaves `Pair with Plain`, of a
record that is neither, without: a bound it does not meet is `E3017`, and its `==` or `equals` is `E4006`, as a method of a
conditional extension is. The condition is judged where the code that asks sees what implements what (`ast.ExtConform.conditions`,
`ast.conditionsMet`); a type parameter meets it, its code being checked against its own bounds. The requirements are met by the
type's own methods and by the methods that extensions add under that `where`; a method with a bound of its own beyond it meets
none (`E3016`). A conformance to an interface that extends `Copyable` (`Cloneable`) holds under conditions that make every type
parameter `Copyable`, as `extension Array implements Cloneable where Element implements Cloneable` does. A type has one conformance to an
interface wherever it is used, so a second conditional conformance of it to the interface, whatever its condition, is `E3941`
as a second unconditional one is (with a method of the same name, `E3006` first). Two that reach one interface through two
that extend it are legal where their heads agree part by part: a part that one names by a typealias and the other leaves without
one is of that typealias (`ast.headsSeen`, `check.agreedThrough`). Two heads that name one part by two typealiases are `E3995` at
the later, their conditions not looked at, since a typealias never chooses which code runs; where two modules that do not see
each other write them, each use in a module that sees both is `E3941`. Every stage gives this answer, whatever the order of the
extensions. Where one extension alone applies to an instance by its type, its `where` is held to the brands: `E3005` where the
interface is asked for. The orphan rule above holds for them alike: a program may declare a conformance of a built-in type to an
interface of the library, conditional or not, which holds in the module that writes it (`extension Array implements
Stringable where Element implements Stringable`), and one that the library declares already, `Array`'s to `Hashable`, is
`E3941`. maxon's parser and checker accept the same declarations and honour the library's conditions on `Array` (`E3017`,
`E4006`); for a program's own generic type maxon's compiler checks no condition, and a use that does not meet one stops in
its lowering (see "Where it differs from Maxon" in DIFFERENCES.md for two overlapping ones).

### Primitives

The signatures and ownership rules of the [primitives](regions.md#primitives-and-slot-keys). An
`Array with T` owns its elements.
Their operations are generic methods that no source declares (`maxon-bin/ast/builtins_library.tsv`), typed, borrowed and moved
like any other method from the signature below, so none of the ownership rules has a special case for them. They are
declared in the stdlib module, so a name resolves to them last, after the module's own, the root's and an exported
one anywhere.

| Type | Operations |
|---|---|
| `FixedArray with N T`, `FixedArray with T` | built-in fixed-size array: an array whose count never changes, which its type states (`with 3 Int`, a literal from 1 to 4294967295, `E2069`) or, runtime-sized, its value. `create()` and `create(value: x)` where the type states the count, `create(n)` and `create(n, value: x)` where it does not (`E3194` for the other form), each zeroed where no `value:` is given and `T` has a zero value (`E3106`), and a constant `n` gives the type that states it; `Alias from [a, b]`, of exactly the count a counted alias states, or stating the literal's; `count()`; `get(i)`, which lends the element as an array's does, and `set(i, value: v)` where `T` is `Droppable`; `refill(x)`, which consumes `x`: copies of it over every element, the last `x` itself. A get or a set at an index the range analysis proves inside the count cannot fail and compiles to the access with no check (see "Proven accesses" in COMPILER.md); for a type that states its count, a constant index outside it is `E3005`, and any other index throws `ArrayError.indexOutOfBounds` as an array's does, so it needs a `try` (`E3057`, naming the ranged type that would prove it). No slot of a fixed array is ever empty, so a read of one has no test for an empty slot. A `FixedArray with N T` is a subtype of `FixedArray with T`, so it goes where one is taken and a join of the two is the runtime-sized type. `for x in xs` walks it as an array; inside an `extension FixedArray` its `Self` states no count, one body serves every count, and `countof(Self)` and `Self{}` (that many zero elements, `E3106` at an instance whose element has no zero) read the count of the instance: in a method the receiver's, in a static one it takes before its parameters (see "`sizeof(T)` and `countof(T)`") |
| `Array with T` | `create(n)`, `n` zero elements, where `T` has a zero value or `n` is the literal `0` (`E3106`): an integer or a float whose range takes 0, a `bool`, an enum none of whose cases writes a raw value or carries a payload (its first case), and a record that maxon packs into a word, an inline packed record, whose zero has every field 0 or `false` — a declared type that takes no type parameter, is no service and has no destructor, of at least one field, each a `let` of a `bool`, a `bits(n)` typealias or an integer range from 0, whose widths on maxon's storage ladder (1 bit to a maximum of 1, 2 to 3, 4 to 15, then 8, 16, 32 or 64 bits, and `n` for `bits(n)`) sum to at most 64; the record is held in place in the array, so its zero is its words, each 0. Every other record, a String, a slot key and a type parameter have none, and the same rule decides `resize` and a fixed array's zeroed `create` and `Self{}`; `filled(n, value: x)` where `T` is `Copyable`; `count()`, `isEmpty()`; `get(i)`, which lends the element where it is (the array still owns it: a copy is `.clone()`, and a value that owns nothing is read, see "Ownership"), and `set(i, value: v)`, where `T` is `Droppable`, both throwing `ArrayError.indexOutOfBounds` past the end, except where the range analysis proves the index inside the count (see "Proven accesses" in COMPILER.md); `push(value)`, which adds one element; `append(other)`, which consumes `other`, another array of the same type, the `toArray()` of a slice among them (an element is `E3005`, as in maxon: that is `push`), and moves its elements in after the last, whatever they are, in one reserve and one copy of their bytes (`rt.array.appendMoved`), which leaves `other` with none, so that its drop frees its buffer alone: a copy is written `a.append(b.clone())`; `a.append(a)` is `E3186`, under the rule that no two names reach one place in a call (see "Where it differs from Maxon" in DIFFERENCES.md): write `a.append(a.clone())`; `growFilled(n, value: x)` and `refill(n, value: x)`, where `T` is `Copyable`, consume `x`: the copies come first and `x` itself is moved in last, or dropped where nothing is added; `insert(at, value: v)`, which clamps `at` to the count; `remove(at)` and `pop()` return `T` and throw `ArrayError`; `swapRemove(at)` is `remove(at)` in constant time, the last element moved into the gap, so the order of the rest changes; `dropEmpty()` |
| `ArrayView with T` | a view of a run of an array's elements: a lent value that owns nothing, which holds a borrow of the array (see "Borrowing values"), so nothing drops or copies the elements through it, the array cannot change while it lives, and it is never stored, captured or returned past the array. An array's `slice(start, endIndex: e)` makes one of the elements from `start` up to `e`, copying nothing, so it needs no `Copyable`, and throws `ArrayError.indexOutOfBounds` where `start` is past `e` or `e` past the count (maxon's slice copies: see "Where it differs from Maxon" in DIFFERENCES.md); an `Array with T` or a `FixedArray` of `T` given to a `let` parameter of `ArrayView with T` is lent as a view of the whole array, with no copy, and never the reverse: a view is no array, and a `mutates` or `consumes` parameter takes a view only. `count()`, `isEmpty()`; `get(i)`, `first()` and `last()`, which lend the element where it stands in the array, read-only, and throw `ArrayError.indexOutOfBounds` outside the run, except where the range analysis proves the index inside the view's count (see "Proven accesses" in COMPILER.md); `toArray()`, where `T` is `Copyable`, copies the run out into an array of its own; `slice(start, endIndex: e)` is a view of a run of the view, which sees the same array and throws as an array's does; `for x in v` lends each element where it stands, read-only, and `for (i, x) in v.enumerated()` gives its index too, as an array's loop does, and a loop over a view that is no variable holds the array while the body runs (`E3186`); `equals(other)` and `contains(x)` compare the elements in place, of the types an array's built-in methods compare in place (an integer, a `bool`, a `String`, an enum; `E3004` for any other); `findFirst(x)`, of an `Equatable` element, is the index of the first equal element and throws `ArraySearchError.notFound` where none is, the library's one search for an array and a view (`stdlib/collections/array`), which also has `findFirstWhere(keep)` (the index of the first element `keep` holds for, throwing the same error), `containsWhere(keep)`, `binarySearch(target)` of a `Comparable` element and `binarySearchBy(probe)`, each answering the index in the view and, for the binary searches, whether the element is there; `readWord64(at)`, `readWord32(at)` and `readWord16(at)` of an `ArrayView with Byte` are a `ByteArray`'s over the run, with the same proofs of their room. A generic function's `ArrayView with T` parameter takes an `Array with T` too, whose element fixes `T`. A record or a tuple keeps a view among its own words; a union case may not hold one (`E3927`), since it would keep it in a box of its own |
| `SlotKey with T` | no operations; `==` and `!=`. The library tiers alone (`E3185`) make one of a word, `SlotKey.fromWord(w)` through a typealias of the instance, and read its word, `key.word()`, a `Count`: each is the word itself, which a slot map of the library packs its slot and the slot's generation into |
| `__ManagedMemory with T` | maxon's raw buffer, which only the library tiers name (`E3185`): the box of an array, seen through maxon's buffer operations, each the array operation that does the same, so there is one implementation of each on either target. `length()`, `capacity()`; `get(i)`, which lends the element as an array's does, throwing `__ManagedMemoryError.indexOutOfBounds` past the end (a buffer is only ever an array's, which has no empty slot below its count); `set(i, value:)`, `swap(i, j: j)` (an exchange in place, no copy), `append(other)`, `remove(at)`, `swapRemove(at)`, `clear()`, `slice(start, endIndex:)` (a copy), `grow(n)` (`reserve`), `setLength(n)` (`resize`), which are the array operations of the same name, and `__ManagedMemory.create(capacity, elementSize:)`, an empty buffer with room for `capacity`, typed by the call as "The raw surface is the library tiers'" says (see "Where it differs from Maxon" in DIFFERENCES.md for what is not provided). `xs.managed` is the buffer of an array: the array itself seen as one, so it is borrowed, moved and dropped as `xs` is (`let m = xs.managed` moves `xs`) |
| `__SlotArray with T` | the slot array of the library's slot tables, which only the library tiers name (`E3185`): an array whose slots below its count may be empty. It is `Array with T` under another name, the same box and drop and copy, and each operation is the array operation of the same name at the same intrinsic: `count()`, `push(value)`, `get(i)` (a lend, throwing `ArrayError.emptySlot` at an empty slot) and `clear()`, as an array's. Its own are the operations that leave or meet an empty slot: `create(n)`, `n` empty slots, legal for every element; `adopt(array)`, the slot array of an array, every slot filled, which consumes the array and takes its box as it is, with no copy, for a library collection that takes an array literal as its slots; `clear()`, which drops the element of each filled slot, skipping the empty ones, and keeps the buffer; `dropEmpty()`, which ends a slot array whose every slot is empty and, unlike an array's, tests nothing, as the slot table that calls it tests its own count of elements;; `clearSlot(at)`, which drops the element at an index and leaves the slot empty, a hash table's tombstone, and its two other halves, which drop nothing, so a slot table holds an element without `Droppable`: `fillSlot(at, value: v)` moves a value into an empty slot and traps past the end or at a slot that holds an element, and `takeSlot(at)` moves the element out, leaves the slot empty and throws `indexOutOfBounds` past the end and `emptySlot` at an empty slot; `lendSlot(at)` lends the element at an index with the access its caller has to the slot array (a place in it, see "Ownership"), trapping past the end and at an empty slot, the one unchecked access that a SlotMap's and a List's `get` lend through (of byte-sized elements, which it packs, the element's byte, see "Ownership", the bytes lent by address); and `createCursor()`, a `__SlotArrayCursor with T` at its first slot, which a SlotMap's and a List's iterators walk. A slot array has no `.managed`: a buffer is only ever an array's. An empty slot of a managed element is 0, maxon's, the empty place a drop does nothing with, so dropping a slot array drops only the full slots, and a copy keeps an empty slot empty; `get` and a cursor's `peek` of an empty slot throw `emptySlot`, and a read that lends it (`lendSlot`, a cursor's `current()`) panics with maxon's `empty slot: element N of the array was never filled`, so no element that is not there is ever lent. Over a scalar, or a record held in place, an empty slot is the element 0, so those tests catch a misuse only where the zero is no value of the element; which slots are filled is the slot table's to know (a List's count, a SlotMap's live keys, a Slots' flag of each slot, a Cell's count of none or one), and the slot array has no `isFilled`. A plain `Array` has none of these operations, so it never has an empty slot below its count |
| `__GroupMemory with (A, B)` | this compiler's raw buffer of the groups of a swiss table, which only the library tiers name (`E3185`), laid out as Go's map lays out its groups: each group is a control word and then eight pairs, the first half of a pair beside its second. `create(groups, control: w)` makes the groups, each control word `w` and each pair empty; `groups()`; `control(g)` and `setControl(g, value: w)` read and write a group's word as it is; a pair is named by its group and its index in the group: `first(g, index: i)` and `second(g, index: i)` lend a half (a lent managed half that is empty panics, as an array's empty slot does, and names the pair by its index over every group), `put(g, index: i, first: a, second: b)` and `setSecond(g, index: i, value: b)` move halves in and drop what they held, `takeFirst(g, index: i)` and `takeSecond(g, index: i)` move one out and leave it empty, and `clear(g, index: i)` drops both. A group past the end and an index past the group trap, and `create` of more groups than a word counts the units of panics. It is an array box of the units that every half lies at (`ir/groups.maxon`), so a read is a load; its drop and its copy go through each half by its type, an empty managed half being 0 |
| `__Builtins` | maxon's raw intrinsics, which only the library tiers call (`E3185`), each the built-in that does the same: `currentProcessId()` is `Process.id()`, `currentTimeNanos()` `Clock.nowNanos()`, `currentTimeMs()` `Clock.nowMs()`, `tickCountMs()` `Clock.osTickMs()`, `threadCpuTicks()` `Clock.threadCpuTicks()` (the calling green thread's CPU time, on whichever threads it ran, as maxon's: cycles on Windows, nanoseconds elsewhere), `currentUnixTimeSeconds()` and `currentUnixTimeNanos()` `WallClock.nowUnixSeconds()` and `WallClock.nowUnixNanos()` (the calendar, signed, from `GetSystemTimePreciseAsFileTime` and `CLOCK_REALTIME`; the interpreter's starts at a fixed second and moves by its clock's steps); `floatToBits(x)` is the 64 bits of a double as a `FullRangeInt`, a reinterpretation that the library's float hash folds, and `bitsToFloat(bits)` the double of 64 bits, the only way to make an infinity or a NaN, which `Math` uses; `fillRandom(buffer)` overwrites every byte of a buffer of bytes with the system's entropy (`rt.random.fill`, drawn as the hash seed is, from the system's entropy in one request, or several where a call is capped) and gives 0, or non-zero where the system refuses them, as maxon's does, on which `Random` panics; `ucdByteAt("__ucd_bmp", offset: cp)` is the General_Category byte of a BMP code point, maxon's numbering (Cn 0, Lu 1, ...), and `ucdI64At("__ucd_supp", index: i)` the `FullRangeInt` entry `i` of the 806 sorted ranges of one assigned category above the BMP, its first code point in bits 0 to 20, its last in bits 21 to 41 and its category in bits 42 to 46, the raw reads `stdlib/text/generalcategory/unicodeCategory.maxon` is written on (`specs/builtins-ucd.md`): each has a declaration, so the second argument is labelled by its declared name (`E2053`, `E3037`) and the first, the table's label, is not (`E2052`); the label is a string literal (`E2010`, at the token) that names the table the intrinsic reads (`E2070`), and a call that stops after it is `E2010` at the `)`, as maxon's parser, which reads the two calls' arguments itself, refuses them. `tools/gen/unicode` writes the tables as strings in `runtime/ucdtables_gen.maxon` and `maxon-bin/dev/interp/ucdtables_gen.maxon`. The BMP table has one digit per code point and a supplementary entry has eight digits of six bits each. `ucdBmpCategory` and `ucdSuppEntry` in `runtime/ucd.maxon` and its interpreter copy read them and panic on an out-of-range index. `trailingZeros(word)` is the count of 0 bits below a `Count`'s lowest 1 bit, 64 for 0, the IR's `ctz`, by which `Map` reads the first match of a control word; `mulHigh(left, right)` is the high word of the 128-bit product of two `Count`s, the IR's `mulhi` (one `mul` on x64, `umulh` on arm64), which the old compiler lacks and this compiler's `Poly1305` is made of; `hashBytes(bytes, at, count, seed)` and `hashText(text, seed)` are maxon's seeded hash, its fold of a span of a `ByteArray`, a span past the end a panic, or of all of a String under a `HashDigest` seed (a word's fold is no intrinsic: it is the library's own code, `Hasher.maxon`'s `hashWordOf` over `runtime/hashfinish.maxon`'s text, in software on every tier): a span by the process's tier, maxon's software fold (`runtime/hashfold.maxon`, which the interpreter runs too, as `hashfold_gen.maxon`) or its AES rounds (`runtime/hashaes.maxon`, maxon's `aesHash` routine), which the start chooses as maxon's `__hash_init` does: the AES tier where the processor has AES (`__Builtins.cpuHasAes`), or the one `MAXON_HASH_TIER` names (`aes` or `software`; an empty one is none), a name that is no tier and a tier the processor cannot run refused with maxon's line on stderr and exit 1, and the tier kept in the hash state so a hash reads one word for it; the interpreter has the software tier alone, and `hashSeed` is the tier's fold of no bytes under the secret; `elementsHashAsStorage()` and `hashArrayStorage(array)` are maxon's floor of an array's `hash()`: the first is whether the one type parameter of the enclosing type or extension that a bound holds to `Hashable`, or to an interface that extends it, hashes as its storage in an array (`ast.storageHashes`: an integer of any width, or a payload-free enum whose `hash()` and `equals` are the ones the checker gives it), which the instance being lowered answers, a function that has no such parameter or several being `E2015` in maxon's words; `elementsAreBoxed()`, this compiler's own, is whether an array holds an element of the one type parameter of the enclosing type, or of the type an extension extends, as one pointer to a box, whatever bounds that parameter has (`E2015` where there is none or several, and in an extension of an interface, whose `uses` names associated types); each of the two asks for the element type as `sizeof` does (`E3162`), and an `if` on either is lowered as one arm (see "Lowering" under "Generics"); `boxesAsAddresses(array)` and `boxComparatorAsAddresses(cmp)`, this compiler's own, are what the library's sorts move the elements by that `elementsAreBoxed()` holds for: the array itself seen as an `Array with __Address`, the addresses of the boxes, each as wide as a pointer, and a function value that borrows its parameters (a row's parameter type `AnyFunction`; anything else is `E3005`) seen as one of those addresses, since a lent box is its address; neither runs any code, the array owns every box throughout, so what writes through the view must leave each address there once and no owner takes the view of an array (a variable, a field, a return, a `consumes` parameter, an interface value: `E3900`), the view of a function value borrows what its closure does, and an element held any other way traps; `hashArrayStorage` is the fold of the bytes of an array's storage under the process's seed, which takes an array of any element (a row's parameter type `AnyArray` in `maxon-bin/ast/builtins_library.tsv`; anything else is `E3005`, in maxon's words) and folds the bytes of an array held one to a byte (`rt.hash.bytes`), the words of one held a word to an element, least significant byte first (`rt.hash.words`), and the bytes of one of an integer type that no alias names, as a bare literal's, each widened to a word (`rt.hash.widenedBytes`), since that element is maxon's `int`, which its array holds in eight bytes; it gives a `HashDigest`, whose `HashValue` the library takes, where maxon's gives the `HashValue`, which is the library's own typealias here and no built-in can name, so `stdlib/core/Array.maxon`'s `hash()` wraps it in `hashValueOfDigest`; `readBigEndian(bytes, at, width)` and `readLittleEndian` the `OrderedWord` of the 2, 4 or 8 bytes at an index, the first the most or the least significant, throwing `ArrayError.indexOutOfBounds` when they are not all inside, and `appendBigEndian(bytes, word, width)` and `appendLittleEndian` the append of a word's low bytes in that order; the width is a constant 2, 4 or 8 (`E3005` otherwise, in maxon's words, as is an integer for `floatToBits`). `OrderedWord` and `HashDigest` are built-in `bits(64)` aliases (`maxon-bin/ast/builtins_types.tsv`). `hashSeed()` is the fold of no bytes under the process's secret, which a `Hasher` starts from, and `drawHashSeed()` a fresh secret (`HashSeed.random()`). The start of a program whose live code reads either, or folds a span, writes the process's hash state before `main`, from the 16 hexadecimal digits that `MAXON_HASH_SEED` pins (a pin that is not exits 1 with maxon's message, an empty one is none) or from 8 bytes of the system's entropy (Windows' `ProcessPrng`, loaded by name only then, Linux's `getrandom`, macOS's `getentropy` and `wasi:random`), without which the program ends there; `hashSeed()` is one load of its first word, and a pinned process draws a fixed sequence of seeds from the secret. The interpreter draws an unpinned secret from its own random numbers, so a run stays deterministic. A program that never reads the state reads neither the variable nor the entropy. The gate pins `MAXON_HASH_SEED` for every program the test runners start (`tools/gate/suites`), as maxon's harness hands its programs the run's seed. Only a program built with `--hash-env`, as the runners build every one, reads the two variables; any other draws its secret and takes the processor's best tier (see "Where it differs from Maxon" in DIFFERENCES.md). The subprocess rows are maxon's `subprocess*` (`specs/subprocess-builtins.md`), the floor of its `Subprocess.maxon`, as far as their first step goes (`runtime/spawn.maxon`): `subprocessSpawn` takes fifteen words (the argv blob of NUL-ended tokens and `argc`, the working directory as a cstring, the environment block and `envInherit`, the kind and data of the standard input with its length, the kind, data and limit of the output and of the error, and the flags) and gives a handle, or -1 with `subprocessLastErrorCode` (the failed step above 32 bits, a code in Win32's words in the low ones, a POSIX errno mapped to 2, 3, 4, 5 or 31 as maxon's runtime does) and `subprocessLastErrorMessage` (`os error N`, empty while nothing has failed) saying why, or -3 where a start failed after its child ran and its end of the child's tree did not finish (which the library throws as `treeNotEnded` with the cause `TreeEndCause.start`); `subprocessGetPid(handle)`; `subprocessWaitCollect(handle, ms)`, which parks until the child has exited and its output has ended, `ms` milliseconds have passed (0 for no deadline) or a collected stream exceeds its byte limit (0 allows no bytes), ending a running child at a deadline or excess and keeping the collected prefixes; the readers of the result it gives, `subprocessResultStatusKind` (exited 0, signalled 1, timedOut 2, treeNotEnded 3, reapedElsewhere 4, cancelled 5 where cancelling the collecting coroutine ended the wait and left the child running, inputRefused 6, outputRefused 7, errorRefused 8, outputTooLong 9, errorTooLong 10, outputTooLongTreeNotEnded 11 and errorTooLongTreeNotEnded 12), `subprocessResultStatusCode`, `subprocessResultStdout` and `subprocessResultStderr` (a fresh buffer each), `subprocessResultDurationMs` and `subprocessResultRelease`; `subprocessReleaseHandle`; and `subprocessResolveOnPath`. `managedIsNull(buffer)` is maxon's test of a buffer that a producer may answer with no record, 1 for none: every producer here answers a buffer, empty where maxon's answers none, so it is 0. `commandLineArg(i)` is maxon's: the program's argument at an index, its own name first, in a fresh buffer of bytes that `String.init` reads, empty past the last (`rt.os.commandLineArg`: the words the process started with on Linux and macOS, and `GetCommandLineW` split by the C runtime's rules on Windows, keeping only the argument asked for). `forceSegfault()` is maxon's deliberate fault (`rt.forceSegfault`, a store through address 0 in `runtime/Process.maxon`), which the fault handler turns into `panic: nil pointer or invalid memory access`, its fault address and exit 2; the interpreter stops the program with the same line and exit code, and the spec runner leaves the ` at rip=0x... diag_base=0x...` tail of a fault's panic line out of the comparison, as maxon's runner does. A handle and a result are each a word that names a slot of the runtime's table and the generation that slot is in, as a `SlotKey` of the library's `SlotMap` does, so a word that names nothing live (`-1`, one never given, a released one, a child's where a result's is asked for) answers -1 (0 and an empty buffer for the readers of a result), never a fault. A spawn that this step does not serve (see "Where it differs from Maxon" in DIFFERENCES.md) is refused as a spawn that fails, and one whose words are malformed (a blob that is not `argc` tokens, a NUL in the working directory) as `spawnFailed`. `cpuHasAes()` and the AES and AES-GCM routines (`aesExpandKey`, `aesEncryptBlock`, `aesDecryptBlock`, `aesCtrXor`, `aesGcmInit`, `aesGcmSeal`, `aesGcmOpen`) are `runtime/aes.maxon` on the processor's AES and carry-less product instructions (AES-NI and PCLMULQDQ on x64, the cryptographic extension on arm64), probed once as the process starts (`cpuAtStart`, which the entry's `rt.runMain` and `rt.mainAlone` call first, before the scheduler, a hash or main, as Go's runtime probes in its init: cpuid and XGETBV on x64, HWCAP of the auxiliary vector on arm64 Linux, one `sysctlbyname` for FEAT_SHA512 on arm64 macOS), so that every `cpuHas` reader is a load and a test of one word that the optimizer copies; under the interpreter `cpuHasAes()` is `false` and a routine stops the program. `cpuHasSha()` and `sha256Blocks(state, data, at, blocks)` are `runtime/sha.maxon`, SHA-256's compression of 64-byte blocks into a 32-byte state of little-endian words on SHA-NI or arm64's SHA2 extension, and on an x64 processor with SSSE3 and SSE4.1 but no SHA-NI on this compiler's own second tier (`shaCompressSse`: each block's message schedule four words to a 128-bit vector, stored with the round constants added to a scratch area of the routine's frame, and the 64 rounds in scalar registers reading it), `sha256Blocks` being the one entry that picks the tier (`shaCompressBest`: SHA-NI, else the vector schedule) and `cpuHasSha()` saying whether the processor has either, probed the same way and refused the same way under the interpreter; where it says no, the library's own rounds run. `sha256KeyedBlocks` and `sha512KeyedBlocks` take what `sha256Blocks` and `sha512Blocks` take and compress it the same way, for input that holds a secret: they wipe what the compression leaves of it (COMPILER.md, "The entries that wipe"). `cpuHasChaCha()` and `chacha20Xor(output, at, key, nonce, counter, data)` are this compiler's own, `runtime/chacha.maxon`: the data XORed with ChaCha20's key stream from a block counter, a group of blocks at once on the vectors (four on arm64, two on x64), into an output from an index (the data itself or apart from it), a key, a nonce or an output of the wrong size or a counter the data would wrap ending the program, on NEON (every arm64 processor) or SSSE3 and SSE4.1, probed and refused the same way. `cpuHasAvx2()` is whether the processor and the operating system run what a function at level avx2 uses (see "CPU levels" in COMPILER.md): its entry is `cpuHasAvx2` of `runtime/aes.maxon`, which answers the probe's bit `featureAvx2` (256), and the probe sets that bit only where leaf 1's ecx has OSXSAVE (bit 27) and AVX (bit 28), XGETBV(0) has the SSE and AVX state (and 6 == 6), and leaf 7's ebx has BMI1 (3), AVX2 (5) and BMI2 (8); it is false on arm64 and under the interpreter. Each of their buffers, and `hashBytes`'s, takes a `FixedArray with Byte` of any count as well as a `ByteArray` (a row's parameter type `ByteBuffer` in `maxon-bin/ast/builtins_library.tsv`), as maxon's do. A `let` buffer of `aesGcmInit`, `aesGcmSeal`, `aesGcmOpen`, `aesGcmSealRange`, `aesGcmOpenRange`, `chacha20Xor` and `chacha20XorRange` (the nonce, the additional data, the text, the key and the schedule, not AES-GCM's key block, which is read whole), `String.from`'s bytes, `__Builtins.fileWriteBinary`'s content (which `File.writeBinary` passes its view) and the bytes of `readBigEndian` and `readLittleEndian` take an `ArrayView with Byte` as well: a row's `Spans` names the entry every call goes to, which takes each such argument as a span (the view's array, start and count, an array's box, 0 and its count) (the readers read a view in line, at its start plus the index). A parameter taken `mutates` stays an array, and a view of what another argument passes `mutates` is refused (`E3186`). |
| `__ManagedMemoryCursor with T` | maxon's position in a raw buffer, which only the library tiers name (`E3185`), made by a buffer's `createCursor()` at its first element, which fails with `__ManagedMemoryError.indexOutOfBounds` on an empty buffer. It holds a borrow of the buffer (see "Borrowing values"), so the buffer cannot change while it lives and it always names an element: `current()` lends it, `index()` is its index, `advance()`, `retreat()` and `seek(index)` move it (`mutates self`) and fail, leaving it where it was, past either end, and `peek(ahead)` lends the element so many places on |
| `__SlotArrayCursor with T` | a position in a slot array, which only the library tiers name (`E3185`), made by a slot array's `createCursor()`: a buffer's cursor under the slot array's name, with the same operations, whose `current()` and `peek(ahead)` meet an empty slot as the slot array's `lendSlot` and `get` do |
| `__ManagedFile` | maxon's owned handle of an open file, which the library declares (`stdlib/system/file/managedFile.maxon`) where maxon's compiler does, and which only the library tiers name (`E3185`, by a row of the table's raw surface for a type the library declares): a record of the handle's word, the address of the runtime's box of the system's fd or `HANDLE` (`runtime/file.maxon`), whose one destructor is `close` (see "Ownership": Destructors), so it has no copy and no drop and every path that opens one closes it or moves it on (`E3919`), as a record that holds one must. `__ManagedFile.openRead(path)`, `openWrite(path)` (made where it is not there, emptied where it is), `openWriteExecutable(path)` (the same, a file it makes getting the executable mode) and `openCreateNew(path, mode: permission)` (exclusive creation, default `FilePermission.normal`) open the file the bytes of a `__ManagedMemory with Byte` name, closed on exec on Linux and macOS and not inherited on Windows, and throw `__ManagedFileError`, maxon's (`notFound`, `accessDenied`, `busy`, `alreadyExists`, else `openFailed`). `readAppending(managed, most: n)` (`mutates self`, `mutates managed`) reads up to `n` bytes after the buffer's length, which grows by them, and gives the count, 0 at the end of the file; bytes that would run past the buffer's capacity are `readFailed` and nothing is read, as in maxon. `write(managed)` (`mutates self`) writes the whole buffer, as many calls as the system takes, and gives its length, `writeFailed` when the system refuses it. `sync()` (`mutates self`) forces the file's data to its device, as Go's `File.Sync` does on each system (`F_FULLFSYNC` on macOS, `fsync` where the file system has no `F_FULLFSYNC`; `fsync` on Linux, made again after a signal; `FlushFileBuffers` on Windows), and throws `writeFailed` with what the system reports, a handle that has no sync (a pipe or a FIFO) refused with the system's error, `EINVAL` on Linux; the file stays open whether or not it throws. Whether they wait on the event queue is decided once, at the open, as Go's `os.File` decides it: a FIFO, a socket or a character device on Linux and macOS, and a named pipe on Windows (a path `\\.\pipe\...`, opened overlapped), park the green thread that reads or writes it until the handle is ready; a regular file, and anything the event queue refuses (`/dev/null` on Linux), is read and written by plain calls in the blocking bracket. One owner holds the handle and a read or a write takes it `mutates`, so no two calls are on it at once. `close()` ends it whether or not it throws, closing the system's handle once, and throws `writeFailed` when the system's close reports an error, as Go's `Close` does, so what was written may not all be in the file; no close runs that the program does not write. The rows under it are `__Builtins.fileOpenRead`, `fileOpenWrite`, `fileOpenWriteExecutable`, `fileOpenCreateNew`, `fileOpenCreateExecutable`, `fileOpenCreatePrivate`, `fileSetPermissions`, `fileReadAppending`, `fileWrite`, `fileSync` and `fileClose`, over its word. **A close and a sync each make one bracketed kernel call, never park the strand and never yield** (see "The close of an open file" in `runtime/README.md` for what it does on each system). The interpreter models these operations on its in-memory files ("The interpreter") |
| `__ManagedPages`, `__ManagedHandle`, `__ManagedExceptionClaim`, `__ManagedHeldThreads`, `__ManagedDebugWatch` | the old compiler's reservation of pages of their own and owned OS handle, here a right of a Mach port, and this compiler's claim of a Mach task's exceptions, table of the threads a debugger holds stopped and entry that a Windows debugger waits for its next event on, which the library declares (`stdlib/system/debuggee/managedPages.maxon`, `managedHandle.maxon`, `managedExceptionClaim.maxon`, `managedHeldThreads.maxon`, `managedDebugWatch.maxon`) and only the library tiers name (`E3185`): a record of words that has no copy, whose last owner's drop releases what it holds, as the old compiler's does. The compiler emits that drop, as it does an array's free of its buffer (the `nativeDrop` rows of `maxon-bin/ast/builtins_types.tsv`, `ast.hasNativeDrop`): the type's drop routine calls the runtime's release with the record's box (`rt.pages.drop`, `rt.handle.drop`, `rt.mach.claimDrop`, `rt.held.drop`, `rt.port.watchDrop`, `runtime/profile.maxon`), which reads its first word and gives the pages back to the system (`VirtualFree`, `munmap`), gives the Mach port's right back, ends the claim (the task's exception ports put back, then every right the claim's record holds and the record given back), ends the wait that is parked on the entry and gives the entry back, or lets every held thread go (a resume, or a detach on Linux, then the lift of the pin the table took over and its pages given back), and then frees the box, so such a record is never held in place and its drop is never a bare free. `release()` (`mutates self`) gives the pages or the right back early, once, and leaves the word 0, which a second release and the drop after it find empty, so nothing is released twice. `__ManagedPages.reserve(bytes)` reserves and commits pages that read zero (base 0 where the system refuses), outside the page heap, so a read of them after their release faults; `base()`, `bytes()` and `lend()` give its words; `__ManagedHandle.adopting(handle)` takes over a right and `handle()` gives the port's name; `__ManagedExceptionClaim.claim(task)` claims a task's exceptions (holding nothing where the task refuses, `held()`) and `port()` gives the name of the port they come to; `__ManagedHeldThreads.open(process, pin)` opens a table (taking over the pin whose token it is given), and `holds`, `add`, `suspend`, `suspendTask`, `resume` and `letGo` hold and let go one thread of it, or on macOS a whole task; `__ManagedDebugWatch.unmade()` holds no entry until `tied()`, which makes it and ties it to the thread's debug object and gives the key that a wait takes. The rows under them are `__Builtins.pagesReserve`, `pagesRelease`, `handleClose`, `debugMachExceptionsClaim`, `debugMachExceptionsRelease`, the `debugWatch*` rows and the `profileHeld*` rows. The interpreter holds a reservation as a region of words at an address of its own (`maxon-bin/dev/interp/pages.maxon`): the box of such a record is marked where it is made (an `alloc`'s `drop`), freeing it gives the region back, and a region still held at the end of the run is a leak; it closes no handle of the system's |
| `ArrayError`, `IterationError`, `__ManagedMemoryError` | maxon's error enums: `indexOutOfBounds` and `emptySlot`; `exhausted` and `atStart`, which the iteration protocol throws; a buffer's, whose first two cases are an array's, named by the library tiers alone, as every `__` name is (`E3185`) |
| `ByteArray` | `typealias ByteArray = Array with Byte`, built in: the same instance under the library's brand, with every operation of `Array`; `String.toByteArray()` is a new one of a string's UTF-8 bytes, and `String.from(bytes)` a string of a copy of them |

A fixed array is an array's box with its count of elements: the instance states the count as one more type argument after the
element, the integer constant (`ast.countedType`, `ast.statedCount`), spelled before the element in a type's name and its link
name (`FixedArray with 3 Int`), and a count the type states is a constant wherever the lowering reads it.

**`sizeof(T)` and `countof(T)`.** Both take a type; `sizeof` admits the bare `int` and `float` as maxon's does, and the bare
`float32`, since it asks about a representation and not a range (`sizeof(int)` is 8, `sizeof(float32)` 4). `countof` of a fixed array that states its count is that count, an integer
constant, and of any other type `E2015`, a runtime-sized fixed array's and the own `Self` of an extension of `FixedArray` written through
an alias (`FixedArray with Element`) included. Inside an `extension FixedArray`, `countof(Self)` (or of the container's own name) is a
`Count` from 1 to 4294967295: a method's is its receiver's, and a static that reads it, builds `Self{}` or calls such a static through
`Self` takes the count first, before its parameters, as a hidden argument (a static that reads none takes none). A call through a sized
alias (`Vec3.blank()`) passes the alias's count, one through `Self` (or the container's own name) passes the receiver's count from a
method and its own from a static, a closure carries the count of the function it is written in, and a call through a runtime-sized
alias, or through `FixedArray` from a function with no count to forward, is the old compiler's `E2015`. `sizeof` is the bytes that a value takes by its declaration,
the same on every target (LANGUAGE_REFERENCE.md, "`sizeof` and `countof`"): a number, a `bool` or an enum the bytes of its type,
a record or a tuple its parts at their natural alignment, a union the value it is held as, and 8 for any other value. Of a
concrete type it is an integer constant; of a type that a generic's parameters build it is a `Count` that each instance computes
from its arguments.

An array holds each element in the bytes of its type, natively and under the interpreter ("Storage" in LANGUAGE_REFERENCE.md);
the program cannot tell, except by how much memory it takes.

**Array and map literals.** `[a, b, c]` is an `Array` and `[k: v, l: w]` the standard library's `Map`, written on one line with at least one element:
`[]` is `E2015`, as in maxon (its element type cannot be inferred). A literal is what the explicit code
does: an empty collection, then a `push` or an `upsert` of each element in the order written, a map's pairs computed in that order,
each key before its value (`ir.lowerMapLiteralAs`), so each element is checked against
`value` (and `key`) as that call's argument is, moved in under the same rules, and a later `upsert` of a key replaces its value. The
element type is the one the context expects when it is an `Array with T` or the library's `Map with (K, V)` (an argument, a return, a field, an
assignment, a typealias'd `let`). Otherwise the elements give it all at once, as the arguments of a call give a type parameter
(see "Calls infer"): `[a, b, c]` is an `Array with T` for the `T` that `f([a], b: [b], c: [c])` fixes for `f(a Array with T, b Array with T,
c Array with T)`, and a map's keys and its values each have one type found so. No order of the elements chooses it. Each element is read by
itself, in the order written, with the type of none of the others; one that has no type alone (`Reading.denied`, `Array.create(0)`, a closure
that names no type) waits for the others to give it, and where every one waits the first is refused as it is alone. Numbers that no alias
names are fitted to what the others join at: a written integer or a `let` of one beside a float is read as a float, a computed integer
is refused there (`E3005`, as `push` refuses it), and a character literal beside integers, in the literal or nested in its
tuples, arrays and maps, is its code point. Arithmetic among the elements joins as the range it computes: `[amt(), b + 1]`
over an `amt()` of `int(0 to 100)` and a `b` of the same is an `Array with int(0 to 101)`. Each element then goes into
`T` as into any place that takes one: a literal or a `let` of bare numbers is built as `T`, a value goes into an interface's box, a closure
read again for an interface result gives its value in one, and what does not go is refused (`E3005`, `E3009` for a float into an
integer). Elements that no one type holds are refused at the later written of two of them, the same two in every order: "the elements of
this literal are 'A' and 'B', and no one type holds both" (`E3005`; "or cast one" for numbers of two aliases; "no common integer type" for
a negative number and one above `i64.max`; two instances of a generic service's messages name both), unless an element is wrong by itself,
which is reported instead. The others are joined before an element that waits is refused: where they do not join by their own types, that is
what is told. An integer that an element that waits holds, and that the signed word of the others does not, joins theirs:
`[(wide, 3), (function(a) gives a, big())]` over a `big()` of `int(0 to u64.max)` holds `big()`'s type beside `wide`'s. A call differs from an
array there: an argument with no type by itself (`Reading.denied`, `Array.create(0)`, a closure that names no type) takes none from the other
arguments and is refused (`E3179`, `E3162`, `E2015`), and so is a literal that holds one beside a literal of bare numbers, as
`both((wide, 500), b: (function(a) gives a, 3))` is. A generic service's message that no
instance types takes the instance that another element names, at any depth (see "The message union"). Bare numbers have
no alias, so a literal of them keeps the range it spans, `[1, 2, 3]` being `Array with int(1 to 3)`, which a `let` reads at any alias that holds it
(`return try [10, 20, 30].get(0) otherwise 0` is an `ExitCode`); a literal inside another takes the whole word instead. A `var` cannot
start from a collection of bare numbers, which could not take another later (`E2004`, as for `var x = 5`): `var xs = [5 as Count, 6]`. A
module-level `let` of a literal is a constant that each use builds again, so it is no place to write: calling a `mutates self` method on it or passing it to a `mutates` parameter is `E2013`, which names the `let`.

**A `let` of bare numbers is a constant**, as in maxon: a `let`, of a function or of the module, bound to an array, map or tuple
literal of bare numbers acts like the literal it holds (`check/refits.maxon`). A `let` of a function bound to a conditional whose arms are
such literals, or such conditionals, is one too, as maxon's merge of literals keeps their columns: a use builds again the arm
that the condition took where the `let` ran (`let xs = [7] if k > 2 else [8, 9]` passes as an `Array with Integer`). A use
that needs an array, a map or a tuple of other integer types, an argument, a return, an assignment, a field, an element or
a parameter's default, builds the literal again as that type, a new value, which a binding to what a call lends from it keeps
(`check.builtAtRead`). A branch of a conditional and an arm of a `match`
that stand at such a place are such uses (`return a if c else [300]`), and so is the `otherwise` value of a `try`, which
needs the type of the call's value (`try rows.pop() otherwise a`). A `let` view parameter, `ArrayView with Count`, takes the
constant built as the array it borrows, `Array with Count`, a value of that statement. Each column is checked at compile
time there: `let xs = [1, 2]` passes to a parameter of `Array with Count` and to one of
`Array with Small`, and its `.managed` (an array literal's too) where a `__ManagedMemory with Count` is needed, the buffer of
the array it is built again as, and a number its type does not hold is maxon's `E3005`, "Value 200 is outside the range of 'Small'
(int(0 to 100))", naming the bound of the column that does not fit. A fix of a refusal of an integer never casts to a
range that no alias names (`as int(1 to 3)` has no spelling): it names the alias the use needs, or there is none. Where nothing constrains a use it reads the `let`,
of the range its numbers span, so the range analysis knows its elements as before. Two such `let`s that meet where
nothing else names the type, the sides of `==` or `!=`, a method that reads its receiver given the other (`a.equals(b)`),
or the elements of an array literal (`[p, q]` of two tuples), fit their joined range. A literal nested in the constant
is fitted to the inner type the use needs (`let t = ((1, 2), 3)` passes as a `((Count, Count), Count)`, and a number
there that the inner type does not hold is refused the same way). A function given to a method of the constant is a use too: the type written for its first parameter, a
closure's (`arr.map(function(x Integer) gives x)`) or a named function's (`arr.map(double)` over `double(x Integer)`),
fits the constant as an array of that alias, checked at compile time. A closure that leaves its first parameter's type
out fits the constant, or an array literal of bare numbers it is given to (`[1, 2, 3].map(function(x) gives ...)`), as an
array of the 64-bit word, so what it gives is not held to the range the numbers span, which maxon's unnamed range is
not either; its arithmetic then needs a `try` where it may overflow the word. A `var` is no constant and is unchanged. A `var` bound to arithmetic
is of the alias that its operands share, where the range the arithmetic computes is inside it:
`var w = i mod 7` over a `Count` `i` is a `Count`; arithmetic over bare numbers alone, or whose range leaves the alias
(`var v = b * 2` over a `Byte` `b`), is still `E2004`. `Items{}` over an alias of an array is maxon's
literal of an `Array` with every field at its default: a new empty array of the alias's element, as `Items.create(0)` is,
written in the body of the type that declares the alias or of an extension that does, as in maxon: elsewhere, and for an alias
declared in no body, it is `E3076` (a field it names is `E3011`), and over a fixed array that states no count `E3194`, since it has no
length to build at.

**A use of a constant `let` at its own type** (a closure's capture, a move into an element, a field, a payload, a `consumes`
argument or receiver, a `return`, another `let` or a branch) takes the `let`'s value as it is there: the literal is not built
again, so what it computes runs once. It moves the `let` where no later use on any path reads it, as any `let` is moved, and
where a later use does it copies the value at the move, as `.clone()` does, so the constant is never `E3102`. A part of a
tuple constant (`t.0`) is taken so too. It copies as well where the `let` cannot be moved from: in a lazy argument, in the
body of a parallel loop, while something holds it (an earlier part of the same literal), beside a lazy argument of the
same call that reads it, which the callee may read after, at a capture of a `let` that is
borrowed, and inside a closure that captured it, since the closure keeps its capture for its next call. A closure inside
that one takes a copy of its own, except where it is only lent, written as the argument of a `let` parameter or called
where it is written, and borrows the capture as it does any capture of a capture.

**A constant that a closure changes** is built as no other type where the change reaches it. A closure that mutates its
captures changes a constant it captured by calling a `mutates self` method on it (a `toString` that takes `mutates self`,
which an interpolation calls, among them), passing it or a part of it to a `mutates` parameter (`exchange`'s among them),
assigning it or a part of it, walking it with `for mutates` (even where the body only reads), writing its element in a
parallel loop, draining it, or through a closure written inside it that does any of these; a statement among these stands
in the handler block of a `try`. What counts is what is written, not what runs: a `mutates self` method that changes
nothing, or a change on a branch never taken, counts too. The literal of the `let` does not hold the change, so a use that
would build it again as another type, in that closure or in a closure inside it, is `E3005`, before the change in the body
as well as after it, since the closure keeps its capture for its next call. Give the `let` its type where it is declared
(`let a = [1, 2, 3] as Numbers`): it is then no constant, and every use reads what the closure holds. A use that takes the
value then needs `a.clone()`, since the closure keeps its capture, and what the constant was joined or compared with may
need the type too (`a if c else [300] as Numbers`). Where the closure that changes it reaches it through a closure that
only reads it, the change was to a copy of its own, which a value that is no constant does not give: the closure that only
reads it declares the copy (`let c = a.clone()`, in a `try`'s handler block) and `c` is what the inner one changes.

**Joined collections of bare numbers.** The branches of a conditional or the arms of a `match` that are arrays (or maps,
or tuples) of bare numbers of different ranges, where no written type is expected of them, join to one of the range that all
of them span, and every literal there and every `let` constant there is built as that: `[1, 2] if c else [300]` is an
`Array with int(1 to 300)`, whichever branch is taken. Any other value there, a variable or a call's result, keeps the
element type it has; where that is not the joined type, the join is refused (`E2028` at a conditional, `E3005` at a
`match`, `E3059` at a `try`), and each value is given one written type instead (`Nums from [300]`). A call that only
literals fixed is built again as the join, as a literal is, a `try`'s call among them. A `try`'s `otherwise` value that is a
`let` of a literal of bare numbers is built as the call's type: a number that does not fit it is `E3005`.

**`Type from value`.** `Alias from [a, b]` is the array literal written as the alias's array: its element type is the alias's
(`Ages from [1, 2]` over `typealias Ages = Array with Age`), so each element must fit it, a `var` may hold it, and the
elements are checked as an argument is. Over a `List` alias (or the bare `List`) it is the list that the literal builds, with
each element appended in order; the bare `Array from [...]` takes the element type from the elements, as a bare literal does,
and the bare `List from [...]` too, except that bare numbers there take the full-range integer, `FullRangeInt`, as maxon's
do: a collection that can grow may later hold any number ("full range if growable"), so `List from [20, 30]` takes an
`insert` of 10. Any other type is written from an array literal or a string literal. `Type from [a, b]` is `Type.init([a, b])`:
the type says `implements InitableFromArrayLiteral with Element` (`E3005`, "Type 'T' does not conform to InitableFromArrayLiteral", at
the type's name, when it does not) and its static `init` takes the array of that element (`E3005` at the type's name when it
takes another). The elements are moved into the array `init` takes, `Set` and a user's type alike, so none is copied. The element
type comes from the head where it states the type's arguments (`Codes from [5, 6]` over `typealias Codes = Set with Code`),
and over the bare name of a generic type from the literal's elements, through the type argument that `with Element` names
(`Set from ["a", "b"]` is a `Set with String`; bare numbers take `FullRangeInt`, as in a bare `List from`), so a type
whose other arguments the literal leaves open is `E3179`. The variable of a `for` over a `let` bound to the bare `Set from`
or `List from` of integer literals, and the element of its `enumerated()`, takes the range the numbers span instead
(`for x in s` over `let s = Set from [1, 2]` binds an `int(1 to 2)`, which adds to a `Count` with a `try` where the
full range is `E3005`): a `let` is never written, and the library's `Set` and `List` change only through a `mutates` or
`consumes` use, which a `let` refuses, so every element is one of the literal's. The collection keeps `FullRangeInt`, so
every other use of it is as before, and over a `var`, an element the head states by an alias or a literal of other expressions the variable is of
the collection's element. The empty literal gives no element, here as for an array
(`E2015`). A type is written from a string literal, `Type from "text"`, which is `Type.init("text")`:
the type, or an extension of it that the module sees, says `implements InitableFromStringLiteral` (`E3005`, "Type 'T' does not conform to InitableFromStringLiteral",
at the type's name, when it does not) and declares `static function init(value String) returns Self`, itself or in an
extension of it, which is called as the written call is, a `lazy` parameter and a `try` for an `init` that throws included.
`FilePath` is one:
`FilePath from "a/b"` is `FilePath.from` that stops the program with "FilePath: invalid path" where `FilePath.from` would
throw. The `init` need not be visible where the literal is written, as in maxon, whose `from` names no function
the author wrote (an array literal's `init` neither): so a type whose `init` is its own keeps every other caller out of it,
and its literal is the only door to what `init` makes without throwing (`HttpFieldName from "X-Made-By"`, while a
program's `HttpFieldName.init(text)` is a call of an undefined function, `E3004`). As in maxon, a module-level `let` may be written from a literal whatever its `init`
runs (`let path = FilePath from "a/b"`). The literal has no interpolated part (`E3971`, see "Where it differs from Maxon" in DIFFERENCES.md).

A refusal of a string literal with nothing interpolated, or of an array literal, where a type that `from` writes of it is
wanted (an argument, a return, a field, an assignment, a default, an element, a branch, an arm, an `otherwise` value, a
comparison or a cast) ends with `write 'Name from "x"'`: the type by its typealias, with its module where another declares
it, and the literal as the source writes it, on one line. Of several literals that meet at one place the spelling that sorts
first is named, whatever their order. None is named where `from` would refuse the literal (an empty one, an element that
does not fit, a type without the conformance), where an interface or a type parameter is wanted, or where the module has no
name for the type (an instance that no typealias names, a type it does not see).

`create` and `filled` are static functions, called through a typealias of the instance (`Counts.create(0)`) or where
the type is known (`Shelf{items: Array.create(0)}`). An operation that changes the primitive takes `mutates self`, and one that adds an element takes it `consumes`.
`dropEmpty()` takes `consumes self`, ends the collection and traps if an element is left: it is how a collection of values with destructors, which cannot be
dropped, ends after every element was taken out. An array's is a test of its count, which is 0 once every element was
taken out; a library slot array's (`__SlotArray`) makes no test, as the slot table that ends it tests its own count of elements.
- **Operations that fail throw.** `remove`, `pop`, `removeFirst`, `removeLast`, `first`, `last`, `next` and `prev` throw
  maxon's error, so a call of one is covered by a `try` like any other that throws (`E3057`), unless the range analysis
  proves it cannot fail (an `Array`'s `remove`, `pop`, `first` and `last`, see "Proven accesses" in COMPILER.md): `try a.pop() otherwise
  fallback`, or `try a.remove(i) otherwise panic("index out of range")` where a miss is a bug. The lowering tests first
  and fails as a compiled throwing function does, with the case plus 1 in the error register, so a failure allocates
  nothing.

- **Collections own their elements.** Adding takes the element `consumes`, so it moves in. Taking one out is `remove`,
  `pop`, `removeFirst` or `removeLast`, which move it out to the caller, owned; the only other way to hold an
  element is `.clone()`. `clone()` of a collection is deep.
-  **A lent element is a projection.** `a.get(i)`, `m.get(k)` and `l.get(h)` lend the element: the array is indexed by a
  `Count`, a list by the `SlotKey` of the element. It is a `let` borrow, never an owned value: returning it or passing it
  to a `consumes` parameter is `E3901`, or `E3900` where the collection itself is borrowed, and `clone()` is the fix. A
  scalar element is copied like any scalar. An element is written with `set`.
- **A miss throws**, as an out-of-range index, a missing key or a stale slot key, and a `try` whose handler panics traps
  there: a range-check guard, safe, and it never touches freed memory. The operations that cannot miss let a program test
  first: `count`, `isEmpty` and `contains`.
- **Exclusivity.** A path gains a second kind of step, an element, and every element of a collection overlaps every
  other one, whatever the indexes say: `a.get(i)` and `a.get(j)` overlap, so `f(a, n: a.get(0))` is refused (`E3186`)
  where the element owns something, while elements of `a` and of `b`, or of `r.left` and `r.right`, do not overlap; a scalar element passed `let` or `consumes` is read into the call and names no place (see "Ownership"). A
  method with an `mutates self` receiver, such as `push`, `insert` and `remove`, overlaps every projection of its
  collection in the same call: `names.push(names.get(0))` is refused, and `names.push(names.get(0).clone())` is the fix,
  while `a.push(a.get(0))` of an array of integers reads the element first. An index, a key
  or a slot key is an ordinary value, read before the call, so `a.get(a.count() - 1)` and `a.insert(a.count(), value: x)`
  are fine.
- **A borrow is held while the rest is evaluated.** Wherever lowering evaluates an operand to a borrow of a managed
  place, then evaluates the next, then uses the borrow, the place stays borrowed through the next. That is an argument
  while later arguments are evaluated, the target of `x.f = v` while the value is, the left operand of a
  string comparison while the right is, each part of an
  interpolated string that is joined from what it reads, until the last part is (the parts are measured and joined once
  all are evaluated), and each part of a tuple, of a record literal or of a case's payload, what it borrows or the place
  it names, until the last part is.
  A call in there that changes an overlapping place is refused (`E3186`): `look(a.get(0), n: drop(a))`, where `drop`
  takes `a` as `mutates`, `a.get(0) == wipe(a)` and `"{p.name}{take(p)}"`. A scalar that is only read is a value by then
  and holds nothing, so `a.get(0).n + shrink(a)` is fine; so is a copy on the left, `a.get(0).clone() == wipe(a)`, or the
  other operand
  computed into a variable first. One helper, `hold`, takes every one of these, and a hold is only a push that is looked
  at when something in the rest changes or moves a place.
- **Slot keys.** A `SlotMap with T` is the library's keyed store of elements (`stdlib/collections/slotmap/SlotMap.maxon`, this compiler's
  own), unordered, not a cache of reusable objects: `insert(value)` gives the key of the element it stores, and the key
  finds it until `remove(key)` takes it out. `get(key)` lends the element, with the access its caller has to the map (see
  "Ownership"): through a `var` or a `mutates` parameter it is changed in place (`try nodes.get(key).visited = true`),
  through a `let` it is read; it throws `ArrayError.emptySlot` for a key that names no element, as `remove` does, so every
  `get` is written with `try`. `contains(key)`, `count()`, `isEmpty()`, `dropEmpty()` and a copy (`clone()`, the keys
  still valid in it) are the rest, and `for x in map` walks the elements in the order of their slots, deterministic and
  unspecified: a program must not rely on it, since a SlotMap is unordered. The elements lie in an array of slots, and a
  slot freed by `remove` is reused by a later `insert`. A `SlotKey with T` is a plain word: copy it freely, store it in a
  field, in an array or in another element, compare it with `==`. It owns nothing. It is the slot and the slot's
  generation, odd while the slot holds an element and even while it is free, so a key whose element was removed finds
  nothing, and a reused slot does not answer to the old key. Only `remove` makes a key stale: `insert` never does, though
  it may move the elements' storage, which is why a place `get` lends does not outlive a change of the map (`E3186`). A
  slot whose generation would pass the most a key holds is retired, never reused. A slot key of one slot map used on
  another slot map of the same element type is not a soundness issue: the lookup fails or finds that slot map's element at
  the same slot. A slot key of another element type is refused (`E3005`). A SlotMap of numbers, `bool`s or enums lends each
  element's own bytes (see "Ownership"). A linked structure, whose nodes keep their places while others are linked and unlinked around
  them (a linked list, a tree, a graph, a cache in order of use), is a `SlotMap` of nodes that name each other by key, as
  `tests/run/lru-cache.maxon` builds one: a `List` is a sequence, with no key or handle of its own.
- **The List is the library's** (`stdlib/collections/list/List.maxon`, this compiler's own), with the old compiler's value API: `List with T` is a
  ring buffer over an array of slots, with O(1) `get(i)` and O(1) work at both ends, `prepend(v)` and `append(v)`
  (amortised: a full ring doubles), `removeFirst()` and `removeLast()`; `insert(at, value: v)` and `remove(at)` are O(n),
  moving the elements on the nearer side of the index. `get(i)`, `first()` and `last()` lend the element with the access
  their caller has to the list, as a SlotMap's `get` does: changed in place through a `var` or a `mutates` parameter
  (`try items.get(i).weight = 0`), read through a `let`; a scalar read out is a value, and anything else is copied only by
  `.clone()`. Each throws `ArrayError.indexOutOfBounds` past the last (or on an empty list), as `removeFirst()`,
  `removeLast()`, `remove(at)` and `insert(at, value: v)` past `count()` do, so each is written with `try`. `count()`,
  `isEmpty()`, `clear()` (which drops every element, so it needs elements that can be dropped: `where T implements
  Droppable`, as `insert` does, since a refused insert drops what it was given), `dropEmpty()` (which ends an empty list,
  as a list of values with destructors ends) and a copy (`clone()`) are the rest. A list grows, inserts and removes only by
  moving elements, so it holds an element of any type. `List from [a, b]` adopts the literal's array as its ring, and
  `for x in list` walks it front to back through the iteration protocol (`ListIterator with T`, a cursor over the ring), each
  element lent, the list held while the body runs (`E3186`). A place `get` lends does not outlive a change of the list. A
  List of numbers, `bool`s or enums lends each element's own bytes, as a SlotMap of them does (see "Ownership").
- **Slots are the library's** (`stdlib/collections/slots/Slots.maxon`, this compiler's own): `Slots with T` is a fixed number of
  slots, each holding one `T` or none, at indexes that never move, over a slot array, so it holds a value of any type with
  no `Copyable` bound; whether a slot is filled is a flag of its own, never read off the value, which may be 0. `create(count)` makes `count` empty slots and `count()` says how many there are;
  `Slots.from(values)` makes a slot for each value of an array, every one filled, with no bound, which is how slots of values
  that cannot be dropped are filled. `isEmpty(at)` is whether a slot holds nothing, as a slot past the last
  does. `put(at, value: v)` fills an empty slot and refuses a full one (`full`), dropping `v` where it refuses, so it is
  `where T implements Droppable`, which a promise meets as a type argument where its result and its error are `Droppable`
  (its drop cancels it): a Slots of such promises has `put`, a refused promise is cancelled, and a slot whose promise was
  taken stays empty.
  `awaitAny(mutates self)` (`where T implements Awaitable`) waits until a slot's promise has finished and gives that slot's index, as an
  array's `awaitAny` does, through the same `rt.async.awaitAny` (`__SlotArray.awaitAny`): it consumes none, and skips an
  empty slot, so a loop takes the slots in the order their promises finish. `take(at)` moves a value out and leaves its slot
  empty, the one door by which a value leaves its slot, and `drain()` moves every value out, in the order of their slots, into
  an `Array with T` (walked with `for v in values.drain()`), leaving every slot empty. `get(at)` lends the value, which stays
  in its slot, so moving what it lends is `E3900`. `replace(at, value: v)` puts a value in a slot and drops what it held, so
  it is `where T implements Droppable`, and drops `v` where it refuses. `dropEmpty()` ends slots that hold nothing, and
  panics where one holds a value: it is how slots of values that cannot be dropped end. Each other misuse is a `SlotError` the caller handles,
  never an abort: `empty` (a take or a get of an empty slot, so a second take of a slot is a handled failure), `full` and
  `outOfRange` past the last slot.
- **The Map is the library's** (`stdlib/collections/map/Map.maxon`), on the design of Go's map: `Map with (K, V)` where `K implements Hashable and Equatable`,
  with maxon's API: `create()`, `insert(k, value: v)` (`MapError.keyAlreadyExists`), `upsert`, `get(k)` (which lends the value
  where it lies, the map's still, so any value can be read, one that cannot be copied too; a copy is `.clone()`;
  `MapError.keyNotFound`), `contains`, `remove`, `count()`, `getCapacity()` and `createIterator()`. A key's 32-bit `hash()` is
  spread to 64 bits under the map's seed (`__Builtins.hashSeed()`, which `MAXON_HASH_SEED` pins in a program built with
  `--hash-env`). A map of at most eight entries is
  one group, where an entry takes the first free slot from the one its hash names, going round the group, so the order of a
  walk follows the seed at every size; past that it is tables, each a `__GroupMemory with (K, V)` (see the table above) of groups of a
  control word and eight pairs of a key and its value, and the directory has an entry for each value of the hash's top bits, in which
  the table of its keys lies; of several entries that share a table the first holds it and the others hold a mark, and a second
  array names the entry that holds it for each, which a lookup reads only while the map has a mark. A lookup reads one control word, matches the low seven bits of the hash against its eight bytes at once by word
  arithmetic, and compares the key of each match; a probe goes on through the groups in triangular order until a group with
  an empty slot. A table grows by doubling when its entries and tombstones pass 7/8 of its slots, and one of 1024 slots
  splits into two by the next bit of the hash, the directory doubling where it must, so where hashes differ no insert rehashes
  more than 1024 slots. It splits only where that leaves each half short of all its entries and, where the directory would
  double, the doubled one has 224 entries of the map for each of its entries. A table that does not split, as one whose keys
  share a hash, grows past 1024 slots and never splits after: it is rebuilt at its size while its entries take at most half
  of its load, and at twice its size otherwise, so a map's memory is linear in its entries for any `hash()`.
  A removal leaves a tombstone only in a full group, and an insert into a table with no growth left first empties the
  tombstones that no probe passes, as Go's does. Its methods carry the bounds their bodies need: storing, growing,
  replacing and removing only move an entry or drop one, so `insert`, `upsert`, `remove` and a literal take `K` and `V`
  `Droppable` alone, and a value that cannot be copied (a record or a union that holds a promise, a noncopyable record) is a
  key or a value, which `upsert` over its key and `remove` drop as maxon's map releases them; `get`, which copies the
  value, takes `V` `Copyable`, and `contains` reads the key in place.
  A key is `Hashable` and `Equatable`: an integer
  alias and a `float` through `PrimitiveExtensions`, a `String` through the library's extension (its `hash()` folds its bytes
  with `__Builtins.hashBytes`, its `equals` is the built-in one, which meets the requirement in place), and a type of
  the program that declares both (`E3017` otherwise).
- **The Set is the library's too** (`stdlib/collections/set/Set.maxon`): `Set with Element` where `Element implements Hashable and Equatable`, a
  `Map with (Element, bool)` whose every value is true, so it shares the map's table and its probing, growth and
  tombstones instead of maxon's own open-addressing table. It has `create()`, `insert`, `contains`, `remove` (whether the
  element was there), `count()`, `getCapacity()` and `createIterator()`, and `for x in set` walks it in the map's order.
  `Set from [...]` is `Set.init` over the literal (see "Primitives", `Type from value`): the elements are moved into the table in
  order, so of two equal elements the first stays, as `insert` leaves it.
- **`Math`** is maxon's (`stdlib/math/Math.maxon`, converted once and edited by hand since it graduated), over `__Builtins.bitsToFloat` and `floatToBits` for the non-finite doubles.
- **Generic code** over a primitive is checked once, as in "Generics": a value of type `T` held by an `Array with T` is
  owned and movable, so a generic container gives an element out with `remove` or `pop`, or `.clone()`.
- **Iteration.** `for x in a` walks an array: each element in turn is lent to `x`, as `a.get(i)` lends it, so a scalar is
  copied and anything else is a borrow that cannot be moved out (`E3900`, `.clone()` is the fix). `x` itself is a `let`
  (`E2013`), and its fields are as writable as the element's: `x.n = 3` needs a mutable `a`, through `var` fields.
  While the body runs, a place the loop walks is held as a match subject is: changing or moving it is `E3186`, and
  `for x in a.clone()` is the fix. The lowering is a loop over the indexes, reading the element in place.
  `for mutates x in a` lends each element to change (see "Where it differs from Maxon" in DIFFERENCES.md). `x` is the
  element of `a`: it overlaps `a` and what holds `a`, in the arguments of a call, for a `let` bound in the body to an
  element of `a`, and for a coroutine that has what holds `a`. `a` may be what a lending call gives, where the call lends
  it to be changed (see "Ownership"): the loop then holds what the call lends from, any part of which `a` may be, so the
  body changes none of it and `x` overlaps all of it.
  `for (i, x) in a.enumerated()` walks it the same way and also binds each element's index, an `ElementIndex`, to `i`
  (`_` for the one the body does not use): the loop is the one over `a` with the index it counts given to `i`, so no
  pair and no iterator is made. `enumerated()` is a form of the `for` over a value and not a method (on a type's name,
  `T.enumerated()`, as `T.drain()`, calls the type's static function), and it walks whatever a `for`
  walks, each the way its own loop does: a `List`, a `String`, a `Map`, a `Set`, a range value and anything else with the
  iteration protocol, also through a type parameter's bounds or an interface value. There `i` counts the passes from 0,
  in a variable the loop adds one to as each pass ends. With one name it is `E2015`.
  `for x in xs.drain()` walks an `Array` by moving each element out of its slot to `x`, which owns it for the pass: the
  body may move it on, and a pass that does not drops it. However the walk ends, the array is left at count 0 with its
  buffer, so its capacity takes elements again: a walk that ends early, by a `break`, a `return` or a failure out of the
  body, drops the elements it has not reached and the one its variable still holds, so such a way out needs them
  `Droppable` (`E3919` at it, `E3213` for promises, naming the variable where it holds one). Elements that
  cannot be dropped (owners of services, promises, values with destructors, values holding one) are walked out so: each
  pass owns its element as a local of the body does, and ends it or moves it on (`E3919` otherwise), and once a walk has
  run to its end the array holds nothing, so dropping it, at its scope's end, an assignment or the end of what holds it
  as a field, drops nothing, until the array is used again (a push, a read, a call that is given it or what holds it:
  a function that is given it `mutates` may fill it, so walk it out where it is dropped). A use of what lies beside
  it, another field of the same record or another variable, is no use of it, so the fields of one record are walked
  out one after another, in any order. An assignment over a record in a field, at any depth, judges each part of the old
  record by itself, as the end of a scope does: a part that a walk left empty or that was moved out holds nothing, and any
  other must be `Droppable` (`E3919` names it), a promise there being cancelled. An assignment to the array gives it a
  value again whatever it gives, a fresh `X.create(0)` too, so an array reset so is walked out, or ended with
  `dropEmpty()`, once more (`E3919` at its end). A record with a destructor is ended by a call of one also where walks
  left all its arrays empty, so no assignment replaces it before that (`E3919`). This, not `dropEmpty()`, is how such an
  array ends with no test at run time. A slot of it is refilled by `exchange` of the element, which drops nothing and gives
  the old value to be ended, where `set` would drop it (`E3919`); a slot that may hold nothing is a union with an
  empty case (`empty`, `open(conn Conn.owner)`), exchanged out and in. `drain()` is a form of the `for`,
  as `enumerated()` is, over an `Array` alone (`E3005` otherwise). The array must be a place the function may change, a
  `var`, a `mutates` parameter or a field of either (`E2013` for a `let`), which the walk holds while the body runs: since the slots it has moved elements out of are empty, the body may not read it, change it or move it, nor
  use what holds it as a whole (`E3186`), though it may use the fields beside it. The lowering is the loop over the
  indexes, each element moved out of its slot, and the scope of the walk empties the array on every way out, dropping
  what is left in place, so a walk allocates nothing.
  A `String` is walked by grapheme cluster, as `count()` counts them (see "Text"): each cluster is lent to `x` as a view
  of the String's bytes, a `String` that owns none, so keeping one is `.clone()` (`E3900` otherwise), and the String is
  held while the body runs (`E3186`). The lowering is a loop over byte positions that reads the String's ASCII bit once:
  where it is set every cluster is one byte and the next starts at the next byte, and elsewhere `rt.str.graphemeBytePos`
  finds where the cluster ends. A pass allocates nothing: the view is two words made in registers.
  Anything else walks with maxon's iteration protocol, wherever its type has it: on a concrete type, through a type
  parameter's bounds (one bound that requires each method), or through an interface value's interface, whose
  requirements the loop calls through the table the value carries, one indirect call each for `current()` and `advance()`
  per pass and one for `createIterator()`, with no box made. A cursor declares `current()`, which gives
  the element and cannot fail, and `advance(mutates self) throws IterationError`, which fails past the last one; a
  collection declares `createIterator()`, which returns a cursor and may throw `IterationError` where it is empty. An extension
  that the loop's module sees may add any of the three, and what the type declares itself outranks it: a type with its own
  `createIterator()` is walked through that, though an extension adds `current()` and `advance()`. A value of a type parameter or
  of an interface is walked only through what its bounds or the interface require. The
  loop calls `current()` and then `advance()` on its one cursor at every pass, so either one taking its receiver
  (`consumes self` or `destructs self`) is `E3996`, since it would leave the next call no cursor. A
  loop over a cursor moves it on in place (a place it is must be mutable, and is held while the body runs); a loop
  over a collection calls `createIterator()` once and owns the cursor, and holds the collection while the body runs where
  the cursor borrows it (see "Borrowing values"), or, where `createIterator()` takes its receiver, moves the collection
  into it, so a use of the collection after the loop is `E3102`. Where `createIterator()` returns borrowed, the loop is
  `for x in h.createIterator()` written out (`check.walkLentCursor` puts that call in the tree): the cursor stays the collection's, moved on where it
  lies and never dropped by the loop, so a second loop goes on where the first stopped. Moving it on changes the collection, which must then be a place that lends it to be
  changed (`E2013` for a `let`, a `let` parameter or a temporary, and through a bound or an interface value whose
  requirement does not take `mutates self`, and where `createIterator()` lends the cursor only to be read, as one in a `let` field is; `E3197` for a frozen value) and is held while the body runs, so a change of it there, a loop over it included, is
  `E3186`; a cursor that `current()` and `advance()` only read may be lent by any value. The collection is passed as the receiver convention of `createIterator()` says, so one that changes its receiver (`mutates self`) takes a place the function may change, as the written call does (`E2013` for a `let` or a `let` parameter, through an interface value as well). Each `current()` is a value of its own, owned by
  `x` until the pass ends, or, where `current()` returns borrowed (a requirement or a method), lent to `x` as an array's
  element is: a borrow of the cursor, which the loop holds, so moving it is `E3900` and `.clone()` the fix. A throw of `createIterator()` or `advance()` ends the loop, and a `createIterator()` that
  throws another error is `E2015`, as is a loop over a value whose type has no protocol (a number), in maxon's
  words, which for a type parameter or an interface value name the requirement to add. The loop calls a requirement as a
  call written in the source does: where two of the interfaces require a method of the protocol it is `E3114`, and over a
  value of a bare interface whose requirement names one of its associated types, `E3120` (see "Interface values"). A string's `bytes()`,
  `codepoints()` and `utf16()` views are such collections.
  A `Map` is walked by its `MapIterator`, table by table in the order the map made them and each in the order of its slots: `current()` lends the entry as a tuple of two
  borrows, the key's and the value's slots (see "Tuples"), so `for (key, value) in m` binds the two as borrows of the
  table, read-only, `_` for one the body does not use, and `for entry in m` binds the pair. The map is held while the
  body runs (`E3186`). The loop is the iteration protocol's: `createIterator()` once, then `current()` and `advance()` per
  entry, `current()` writing the two borrows into two words of the loop's frame, so a pass allocates nothing.
  A range value is maxon's: `a to b` makes the library's `Range` and `a upto b` its `OpenRange` (`stdlib/collections/range/Range.maxon`,
  converted from maxon's and graduated), by a call of the type's static `create` with the two bounds, which are `RangeBound`s
  (`int(i64.min to i64.max)`), so a float or a wider integer bound is refused as an argument of the wrong type is. The
  operator binds looser than `or` and tighter than `x if c else y`, so `1 upto n + 1` is one range over a computed bound
  and `r if c else s` picks one of two ranges; it is the node `RangeExpr`, which resolve binds to the library's type, as a
  map literal is bound to `Map`, so a type of the program named `Range` does not shadow it. Both types implement
  `Iterable` with a `RangeIterator` (`current()`, `index()`, `advance()`, `retreat()`), and have what maxon's library
  gives every `Iterable` (`map`, `filter`, `containsWhere`); maxon's have no `contains`, `count` or clamping either. A
  `for` walks one through the iteration protocol, as any other value whose type has it. At the top of a `for` header, after
  its `in` and outside any bracket, `to` and `upto` are the counted loop's own (the parser's `rangeIsValue`): that loop
  makes no range and is lowered to the plain loop over a counter, so `for i in 0 upto n` costs what it always did, and
  `for i in (0 upto n)` walks a range value.
  `E.allCases` is a new `Array` of an enum's cases and `E.allCaseNames` one of the names of the cases of an enum or a
  union, `Array with String`, in declaration order; no case takes the name of either (see "Member names a case may not
  take"). `allCases` of a union is `E4006`. A loop over either walks the array as any other (`for c in E.allCases` is a loop over a fresh array). The array
  is made with room for every case at once (`rt.array.newWith`, `rt.bytes.newWith`), so no push of a case grows it.
- **Running them.** An array runs natively: heap-allocated, bounds-checked, and freed with what it holds where its owner
  dies (see "The primitives in the IR" in COMPILER.md and "Native freeing" in COMPILER.md).
- **Limits.** A primitive implements no interface (`E3017`).
- **A type that contains itself** is legal wherever a value of it can exist: through an array (`var kids as Array with
  Tree` in `Tree`), a union with a case that holds none of it, an interface or function value, or a handle. Its drop and
  its copy are routines that call themselves (see "Native freeing" in COMPILER.md). Where making a value needs another
  first it is `E4014`, a least fixed point over every type it is made of (`ast.Existence`): a record or tuple needs every
  field, a union the payloads of one case, and `frozen`, `FixedArray with N T` of one or more and `SideTable` their
  element.

### Raw values

A case of an enum, and of a union, may write a raw value after `=`: an integer, a float, a string with no interpolation (`E3940`
for one with) or a character. The first case settles what they are and every later one agrees (`E3032`: `raw value type
mismatch: 'expected int, got float'`), where a case that writes none is an integer, the one after the case before it, from 0,
so the raw value of every case of an enum the compiler makes (a built-in error, a message's await error, a request union's
companion) is its place among the cases; one integer type holds the integers of all the cases, so a negative one beside one past
`i64.max`, and a case that counts up past `u64.max`, is `E3032` at the case that makes it so; no two cases have the same value, a character as a string (`E3031`: `duplicate raw value: 'n'`). A raw value of one of those
four types may be a named constant as well as a literal: `north = key` where `key` is a constant of the module (or of another)
whose value is a literal, or another constant's name, known before the program runs. It has every rule a literal has, judged on
the constant's value: two cases whose constants hold equal values are `E3031`, a constant `"x"` beside a literal `"x"` included;
`fromRawValue` finds it, and interpolating the case writes it. The constants stage reads the value (the check of a constant that
is a float, a String or a Character keeps the literal it holds; an integer constant's value is its span), so a raw value that
names a constant is a literal of the type in everything after it. A part of a constant, an element of a tuple or a field of a
record that a literal factory fills and the parts of those, is what a constant that held its expression alone would be, to a
raw value and to the range analysis alike; a field is known where the factory's body writes it as a parameter or a literal. A raw value that is neither a literal of one of those types
nor a constant holding one, such as a cast of a float or a Character (`0.5 as Ratio`) or an integer that the range analysis cannot give a single value, is `E2045`. Only a raw value
that is no literal type (a record, a function) is a value: where any case writes one, every case that writes a raw value writes
a value, typed as that one is, and a case that writes none stays an integer, `E3032` by its type, with no duplicate check, since
two records or functions have no value to compare.
`.rawValue` has the type of the values: a `Count` or a `FullRangeInt` for integers, a `FullRangeFloat` (a
`FullRangeFloat32` where the values are float32 constants, a literal alone being a `float`), a `String`, a `Character`; but the `.rawValue` of a case written out (`Flag.first.rawValue`) of an enum or a union whose raw values are
integers is that integer as a constant with no alias, as maxon types it, so it takes the alias of the operand it meets
(`flags or Flag.first.rawValue` is a `Flags` where `Flags = int(0 to 15)`, and the value must fit it), while the
`.rawValue` of a value that runs stays a `Count` or a `FullRangeInt`. A float or a string raw value is read when the program
runs in maxon too, so it stays a `FullRangeFloat` or a `String`. An enum is stored as its case's index, so a raw value is
found by a switch on it, and a union value's tag is its case's index while its `.rawValue` is the tag the case writes (`add(dest Id) = 5`), and its `.ordinal` the index.
Interpolating an enum value whose cases write literals or constants of those types writes the raw value (a string, or the character: `{Direction.north}`
is `n` for `north = 'n'`), and an enum with none the name of the case.

**A case named by its raw value.** A string or a character literal standing alone where a case's name goes is a case whose
name is the literal's text and whose raw value is that literal: `"North"` is `North = "North"`, `'N'` is `N = 'N'`, in an enum
and in a union, with no `=` and no payload (`"North" = 1` and `"North"(x int)` are the parser's generic error at the token after
the literal). The name is the text with the escapes of an expression decoded, so `"\x5f\x5fx"` declares `__x`, which is
`E2051` outside the library tier as a written `__x` is, at the literal; a string with an interpolation is `E3940`. The text is
taken as it stands, whatever it is: `"New York"`, `""`, `"1x"` and `"end"` are names, and a character of several code points
(`'e\u0301'`) is one. Such a case is read by its text everywhere a case's name is: `fromName("New York")`, `allCaseNames`,
`.name`, an interpolation, and in `E.North`, a `match` arm or an error message where the text is an identifier. Beside a case
that writes a name, a payload or no raw value the kinds disagree (`E3032`), a literal case and a case of the same text are
`E3030`, and `"N"` beside `x = "N"` is `E3031`.

**The number behind an enum value.** A value of an enum whose cases write integers or floats, or none (its cases' indexes),
is that number in an arithmetic, a bitwise operator and a comparison with a number, as maxon's is: `State.running >= State.idle`,
`ordering == 0`, `Weight.light + Weight.heavy` (6.5, a float), `-w`, `c and c`, `not c`, and wherever a number of its kind is
expected: an integer-backed value passed, returned or stored where an integer range is expected (that its numbers fit), a
float-backed one where a float is, and the value an arm of a match or a branch of a conditional gives there, so that an arm
giving `Kind.ack` and one giving a `Wire` join as a `Wire`. `==` and `!=` of two values of one enum compare the cases, as a match does, and two different enums are not
compared (`E3005`). A case written out is its raw value as a constant; any other value reads the raw value of its case when
it runs (`rawReads`, the switch `.rawValue` lowers to), and is to the range analysis any integer from the lowest raw value of
the enum to the highest, until a condition on it (`if v < 4`) says more. A named constant whose value is a case, or another
such constant, is exactly that case's raw value there too.

**`fromRawValue`.** `Color.fromRawValue(raw)` is the case of an enum that writes `raw`, as maxon's is: a call of the type's
name that throws `__EnumLookupError.noSuchRawValue` (maxon's, declared by no library file, with `noSuchCaseName` after it) when
no case writes it, so it needs a `try`. An enum that writes integers, or none, takes an integer of any range (a raw
value that no value of the argument's type is, is never found: -1 for an argument that is never negative), one that writes
floats takes a float and never an integer (compared by its bits, so a zero and its negative are two raw values), and one that
writes strings takes a `String`, and one that writes characters a `Character`, compared as characters are; any other argument is `E3005` at the argument, as `expected int, got String`. A constant
that no case writes (`HttpStatus.fromRawValue(999)`) is `E3034` at `fromRawValue`, and the call stands for the `try` that
covers it otherwise. A union has none, nor an enum whose
raw values are records (`E3034`, `unknown union case: 'fromRawValue'` or `unknown enum case: ...`, at the type's name), and an
enum whose raw values are functions refuses it as `E2015`. The call is a static call of a function that only it has, of the
intrinsic `EnumFromRawValue`, which lowers to a compare of the argument with the raw value of each case in turn, the
case's index where one is equal and the failure where none is (`ir/enumlookup.maxon`); where every case's raw value is its
index, as in an enum that writes none, the case is the argument itself where one unsigned compare puts it below the count of
the cases (`checkedIndex`), which is how the build cache loads a stored enum.

**`fromName`.** `Color.fromName(name)` is the case of an enum or a union whose name is `name`, a `String`, as maxon's is: it
throws `__EnumLookupError.noSuchCaseName` when no case without a payload has that name, so it needs a `try`. A literal name that no case has is `E3034` at `fromName`; one of a case that carries a payload takes the
payload as the arguments after the name, positional and as many as the case declares (`Container.fromName("value", 42)`,
`E3036` at `fromName` for another count), and is that case's constructor, as in maxon, which cannot fail and so takes no
`try` (`E3944`, which `fix` removes). Any other call lowers, as
`fromRawValue` does, to a compare of the name with each case's in turn (intrinsic `EnumFromName`).
On a user-declared generic union, `Choice.fromName("empty")` infers the instance as `Choice.empty` does, from the expected result
type. A missing type argument is `E3179` even with a `Droppable` bound. A typealias of the instance supplies it directly.

**Member names a case may not take.** A name written after a type's name reads one thing, so a case takes no name of a
member that the compiler reads from an enum's or a union's type: `fromName`, `fromRawValue`, `allCases` and `allCaseNames`
in an enum or a union (a union's cases are also the cases of its `unionCases`), and `unionCases` in a union. Each is `E3006`
at the case (`check.refusesCaseName`). The message union and the request union of a service have a case for each message, so
a message of such a name is `E3006` at each `Service.Message` and each `Service.request` written
(`check.refusesMessageNames`), and a service that writes neither may have it. A static let, static function or instance
method that takes the name of a case is `E3006` too.
`clone`, `name`, `ordinal` and `rawValue` are read from a value, so a case may take them.

**`unionCases`.** A union a case of which carries a payload has the companion enum `Shape.unionCases`, as maxon's does: a
case for each of the union's, in its order and without a payload, so code names, matches and looks up the union's tag
(`Shape.unionCases.circle`, `Shape.unionCases.fromRawValue(2)`, `function describe(k Shape.unionCases)`). Its raw values are
the union's where they are numbers, and otherwise each case's place. The parser declares it beside the union. A union the
compiler makes has one too, whatever its cases carry: a type's message union, a service's request union, the error of a
send and a built-in union (`Box.Message.unionCases`, `Api.request.unionCases`, `Store.put.sendError.unionCases`,
`WaitDeadline.unionCases`), its raw values the cases' places. No source declares that one: it is a structure keyed by the
union (`ast.nestedShape`), made where a module first names it (`check.unionCasesOf`), so a program that names none pays
nothing for it. A companion holds no type parameter, so a generic union's is named bare in a type and in a value, and every
instance has the one.

**Records and functions.** A raw value of a type that is no literal one is a **constant of the program**, checked, ordered and lowered as a
top-level `let` is (`static let` and module `let` alike): a record literal whose fields are constants (`OpMeta{latency: 1}`,
records nested in records, a module's constants), a function named without a call (`doubleFn`, `alpha.doubleFn`), a closure
that captures nothing, or a call of a **literal factory**. A literal factory is a static function of a type that is not
generic, that is itself not generic and throws nothing, and whose body is one `return` of a record literal whose fields run no
code (its parameters, constants and `.clone()` of them: `return Self{latency: latency, memory: memory}`); its arguments are
constants too, so `OpMeta.create(4, isMemory: true)` is the literal with the arguments written in, and a constant of the module
may call one as a raw value does. Any other call is refused as in a constant (`E2045` for a call whose result is a number, an
enum or a bool, `E3220` for any other, which names what may be called), and so is a factory whose body does anything else, a
`print` among it. A field that a literal leaves out takes its default, which runs where the raw value is built ("Stored code
runs at its reader", under "Holders never wait"). Every case writes the same type, which is the type of
`.rawValue` and must be `Copyable`, compared once the expressions are typed; a case of another type or one that writes a
literal or none beside them is `E3032` (`expected Meta, got Other`). The constants stage types the raw values of a type after
the constants and raw values of its module that they name, and a constant after the raw values it reads, so a constant may
read `Flags.first.on` and a raw value another type's, and only a cycle is `E2012`. Naming a case (`Kinds.one`) reads no raw
value, so a raw value may name its own case. A constant depends on every constant and raw value that the code of its value reads,
by the names the code writes and whether or not a run would meet them: in its expression, in the literal that a literal factory's
call stands for, in the body of an operator or of an `init` that a type defines and of the functions these call, in the defaults
that a literal or a call leaves out and the functions those call, and in the body of a closure in any of them. A generic function
is read at the instance it is called at, so a method that it calls through a bound is the type argument's own, as the `hash` of
a key and the `equals` of an element that the library calls are. A function that the body of an operator, an `init` or a function
these call names counts, called or not, and so does what its closures call. In a constant's own expression, a default or a
literal factory, a function named as a value and the calls in a closure do not, so a table of handlers may be read by its handlers.
A call through an interface value is not followed, nor is a send to a service. A cycle through any of these exceptions overflows
the stack where a run meets it. So a cycle through one arm of a condition, the right operand of an `and` or an `or` or an arm of a `match` is a
cycle, read or not, as Go's initialization cycles are (`ir.refuseEndlessConstants`). A default whose argument is given is not
read. A read of a raw value is of the case that its object names, itself (`Kinds.one.rawValue`) or by a constant or a `let` whose
value names one, and of every case's off any other value (`kind.rawValue` of a parameter), which may hold any of them. Functions
that call each other with no constant or raw value between them are a recursion like any other. The expression may build any record,
whatever its constructors say, since it belongs to the type. The type holds no value of its own, only the case's index,
and the read is a switch on it. When every case's raw value is laid out in the data section (see "Constants in the data
section") the arms give the datum of each case, which the reader borrows and a use that takes it copies; otherwise the arms are
the expressions, built where they are read, so a read gives a value that the reader owns (a record is dropped with the
statement, a `let` binds it, a function value is a new closure of the function). Either way the raw value of a case can never
be written through. The type of `.rawValue` of a union is the same, and its tag stays the case's index.

A field of a record raw value that holds no value of its own (an integer, a float, a `bool`, an enum) reads straight off
the enum or union value, as `op.latency` for `op.rawValue.latency`, also off a case that a union names even when it has a
payload (`Op.add.latency`, with `.name`, `.ordinal` and `.rawValue`, which need no value of the union): a field named
`name`, `ordinal` or `rawValue` is reached only through `.rawValue`. A field that holds a `String`, a record or any other
value is read as `op.rawValue.label`. Interpolating such an enum writes the name of the case.

### Format specifiers

`{value:spec}` in an interpolation writes an integer, a float or a `String` in a field, as maxon does; the specifier is the
bytes up to the `}` and is read once, by `ast.parseFormatSpec`. For an integer it is `[0][width][base]`: a leading `0` fills
with zeros after the sign, the width is a minimum, and the base is `x`, `X`, `o` or `b`, where decimal (any other letter, `d`
among them) writes a sign only for a type that may be negative and the others write the bit pattern of the 64-bit word; for
a float `[0][width][.precision]`: the places are rounded half to even from the exact value of the double, and without them
the shortest text that reads back as it, with the sign before the fill and `inf` and `nan` as they are; for a `String`
`[width]q` writes it as a literal with the escapes `\"`, `\\`, `\{`, `\}`, `\n`, `\r`, `\t` and `\uXXXX` of the other control
characters (the C1 ones too), of LS and PS and of the bidirectional controls ("Source text"), padded on the left with
spaces; bytes that are no well-formed UTF-8 are written as they are. A width or a precision past `u32.max` is `E2011`. The text is made by
`formatInteger`, `formatPadded`, `formatQuoted` and `formatFixed` of `runtime/textops.maxon`, which the interpreter shares,
from the exact decimal of the double that `ftoaExact` writes (`runtime/floats.maxon`, `ast.floatExactText`). A value of a type of the
program is given the specifier by its own `toString(format String)` (a `FormattedStringable`), which the interpolation calls
with the bytes of the specifier as they are written; `q` of a type whose `toString()` takes nothing calls that, as maxon does.

### Text

A `String` is its UTF-8 bytes, which need not be well formed: what reads its code points or clusters takes a byte that
starts no well-formed sequence as U+FFFD, one byte long, by the one decoder of `runtime/textops.maxon`, which is Go's
`utf8.DecodeRune`. Besides the byte operations, it has maxon's methods that read it by grapheme cluster: `count()`
is the number of clusters, a `StringIndex` (built-in record; `charIndex()` and `bytePos()` give its two parts) names the
start of one, and `startIndex()`, `endIndex()`, `findFirst(needle)` and `findLast(needle)` give them, the searches throwing
`StringError.notFound` where the needle is not there; `slice(start, endIndex: end)` and `sliceLength(start, length: n)` cut by
them, and `sliceBytes(start, endPos: end)` by bytes, `contains`, `startsWith`, `endsWith`, `equals` and `isEmpty` ask,
`replace(old, with: new)` and `replaceFirst` leave a string with an empty or absent `old` as it was, `trim(chars)`,
`trimStart(chars)` and `trimEnd(chars)` remove the clusters a `CharacterSet` holds (`CharacterSet.whitespacesAndNewlines`
when it is left out) at either end, the start or the end, written in the library (`stdlib/text/characterset/CharacterSet.maxon`, whose one scan
forward over the clusters finds both ends, since a String has no index at a byte position to scan back from) and each a
view of the receiver (`returns borrowed String`); the compiler, which is built without the library, trims its own ASCII
text with `table.blankTrimmed`,
`toLower` and `toUpper` map the ASCII letters only, as maxon's do. `split(delimiter)` gives the pieces between the delimiters as an array of copies, since an array holds no view
(`stdlib/text/string/String.maxon`), `indexAfter(index)` the index of the next grapheme cluster (`StringError.invalidIndex` at the
end), `indexBefore(index)` the index of the one before it, found by a walk from the start (`invalidIndex` at the start), both
written in the library, and `byteAtOrPanic(i)` is `byteAt(i)` under the name maxon's library calls it. The library tiers' doors to the bytes as
a buffer, `addressableBytes()` and `String.init(managed)`, copy them, where maxon's lend and wrap the String's own buffer: a
String owns its bytes, which the String itself may hold where they are few, so there is no buffer to lend. A slice and a trim are a view: a String of the receiver's
bytes that owns none, made in place with no allocation (`rt.str.view`: the address, and a word of the length, the
receiver's ASCII bit and the view bit), which the call lends as a function that `returns borrowed` lends a place (see
"Ownership"), so it is kept only by a copy, `.clone()`; the copy of a view copies its bytes, where the copy of a literal is
the literal. A `var` bound to a view is given views of the same String as code narrows what it reads, with no copy. A String is built by interpolation: there is no `append` and no `StringBuilder` (see
"Where it differs from Maxon"). An interpolation writes an integer, a float, a bool, a String, an enum and a union
itself, and a value of any other type that has a `toString()` giving a String by calling it (`Typing.hooks`). It is the
method that the written call `{x.toString()}` finds: for a type parameter or an interface value the one that its interfaces
require, or else the one that an extension of them adds. A type parameter's value calls it whatever the instance is, an enum,
a union or a built-in type too; only the library's own `toString` of a built-in type is not called, since its text is the one
that the interpolation writes, with the specifier. With a specifier, `{x:spec}`, it is `toString(format)`, found the
same way. A `toString` that takes `mutates self` changes the value as the written
call `{x.toString()}` does, and is judged as it is (`E2013` on a `let`, `E3197` on a frozen value, `E3186` where an
earlier part reads what it changes). The interpolation never gives the value up, so one that takes `consumes self`, or
its format as `mutates` or `lazy`, is `E3187` at the part. A text that `toString` lends (`returns borrowed String`)
is copied into the string from where it lies, and the part holds the places that the result of the written call would hold
(`check.lendersOf`) until the string is joined, so a later part that changes, replaces or moves one is `E3186`; a value
made in the part lives until then. An interpolation measures its parts (a String's length, a literal's
known one, an integer's digit count by `rt.decimalLength`), allocates once (`rt.str.joinRoom`) and puts each part in place
(`rt.str.joinPut`, and `rt.str.joinDigits`, which writes an integer's digits into the buffer with no String of their own; one
that `appendString` is given has its parts added to the array instead),
its ASCII bit the AND of the parts'; an interpolation that is a part of another with no format of its own gives the outer
one its parts (`maxon-bin/ir/joins.maxon`). A part that is an unquoted String is joined from the String it
reads, kept as a handle until the one join after the last part, so the place it reads is held until then; the checker's
ownership pass holds each such part the same way, nested parts included (`strLitOwn`), and both ask the same question of a
part, `ast.textPartBorrows` (with `ast.nestedTextParts` for the parts a nested literal gives), so the two cannot disagree on
which parts are read at the join. A later part that moves or changes the place is refused (`E3186`), whichever part it is:
`"{s} {take(s)}"` as much as `"{s}{take(s)}"`. A part of a type parameter is held as a String would be, since an instance
may make it one. An assignment whose value is an interpolation that starts with the assigned place
itself, `s = "{s}..."` (a local, a field of a place, or an element at a literal or immutable index, through a `mutates`
parameter too), appends: the assignment consumes the old String, so where its owned bit is set (not a literal, whose bytes
are the executable's) and its box has room (`boxCapacity`, the size of the heap's slot or large block, read from the box's
header) the parts go in after its bytes, and otherwise it moves to a buffer the growth policy sizes; the old buffer is
freed only after every part is in, so a later part that reads the place, as in `"{s}{s}"`, reads the old bytes. The
growth policy is maxon's (`__managed_grown_cap`, Go's `nextslicecap`) and the only one, for an array, a byte array and a
String (`grownCapacity`, `runtime/growth.maxon`): below 256 a buffer doubles, above it the step is
`(capacity + 3 * 256) / 4`, easing toward 1.25, an ask that outruns doubling is taken as it is, and no capacity is below 4.
A buffer that grows then takes the whole of its box, as Go's `growslice` rounds its capacity up to the size class
(`boxBytesFor`, the one statement of the sizes of the heap's boxes): as many whole elements as the class, or the run of
pages less its pad, holds. A reserve and a count stated at creation are exact.
Their code is `runtime/textops.maxon`, which the executable links and `tools/gen/builtin` copies to `maxon-bin/dev/interp/textops_gen.maxon`
for the interpreter, so one text says what each means; a search gives its position plus 1 so that 0 is no match. The two UCD
intrinsics' readers are `runtime/ucd.maxon`, which `tools/gen/builtin` copies to `maxon-bin/dev/interp/ucd_gen.maxon` alone, since the
parser's copy of the text operations reads neither table.

Clusters follow the rules of UAX #29 (GB1 to GB9b, GB11, GB12 and GB13) from the Grapheme_Cluster_Break and
Extended_Pictographic values of Unicode 16.0.0, which `tools/gen/unicode` writes from the data files in `runtime/ucd/` to `runtime/unicode_gen.maxon` and `maxon-bin/dev/interp/unicode_gen.maxon`: a string of the first code point of each run
of one class and its class, searched by halves, with the Hangul syllables computed from their place in the block. Maxon
joins only the marks in a few ranges; here every Extend, SpacingMark and Prepend code point joins. The Indic conjunct rule
GB9c is not implemented. `StringIndex` is `Equatable` and `Comparable` by its grapheme index alone
(`stdlib/core/String.maxon`), and `String` has `split` (`stdlib/text/string`), as in maxon, but a piece is one `findFirst` of the rest of the string, not a `contains` and then a
`findFirst`: a library function that asks whether a text holds a needle and then where searches twice, and a `replace` that returns a copy
when nothing matches is not guarded by a scan (`FilePath.toSlash`).

The search behind `contains`, `findFirst` and the searches of `replace` and `split` is `stringFind` of `runtime/textops.maxon` (the text
that the interpreter and `maxon-bin/syntax` share). `stringFind` is the dispatch on the needle and the room, and it is no more than that for a
needle of one byte: it tests the needle's length (`strFindText`, the search of a needle of any other length, is another function, so that its
byte loop's registers are not saved by a call that has no use for them), the place `from` against the text, and the bytes that remain, and
its first call or loop is the search: from 16 bytes (`strSearchLeast`) `strFindByte`, from 8 bytes `strFindByteShort`, else a byte loop of at
most 7 bytes. A call is therefore two layers (the program's call of `stringFind`, and its call of the search), with no frame of saved registers
in either on the way to the first compare, and the first compare is the first vector's read for a text of 16 bytes or more. `strFindByteShort`
(the shared text, so the interpreter and the parser hold it too) reads two words, the one at `from` and the last of the text, which starts at or
after `from` and has no byte that the first word did not already look at where fewer than 16 bytes remain (so neither word is masked), each a
`readWord64` that its `requires` proves in the text, with no loop, no call and no bounds test.
A needle of one byte from a place with 16 or more bytes left is searched by `strFindByte`,
which each of the three modules that hold the text defines, as each defines `strKnownSimple`. The runtime's is `spanFindByte`
(`runtime/bytesearch.maxon`) over the text's bytes, the search that `__Builtins.bytesFindByte` makes of a run of bytes too. It
reads the vector of 16 bytes at `from` first, compares it with the byte spread over a vector and returns at a hit there, whatever the length of the
text: nothing of the wider search (the size of the rest, the processor's features, a vector of 256 bits) is set up before that vector has
shown no match, so a hit near the start of a long text costs what a hit in a text of 16 bytes costs. A miss goes on from `from + 16`: on x64,
where 176 bytes (`spanAvx2Least`, 192 from `from`) or more remain after that vector and `__Builtins.cpuHasAvx2()` says the
processor has AVX2, to `spanFindByte256` (a function at level avx2, below); everywhere else, and where fewer remain, here: it
reads the text two vectors of 16 bytes at a time (`__Raw.vectorLoad` at addresses that the loop's condition keeps inside the text, so
no bounds test a trip), compares each with the byte spread over a vector (`vectorCompareBytesEqual`), takes the union of the two
(`vectorOr`) into one mask (`vectorMatchMask`) that a trip tests once, and on a hit the first vector's mask, whose lowest set bit
over `vectorMatchStride()` is the place of the first match (1 on x64, 4 on arm64), and then the second's (the loop's one exit to the next trip
is a `continue`, so that the loop is the compare, its test and one jump back, and the code of the hit lies after it); then one vector more where
more than 16 bytes still remain; the last 16 bytes of the text are the last vector read again, and need no mask for the bytes looked at before,
since the search ended at the first vector that had a match. `spanFindByte256` (x64 only, under `#if arch(x64)`: a 256-bit vector is `E5901` on arm64, so the
arm64 build of the runtime holds no 256-bit code) is the same search on 32-byte vectors, two a trip (`vector256Load`,
`vector256CompareBytesEqual`, `vector256Or`, `vector256MatchMask`: one mask, one test a trip), then one vector, then the last 32 bytes read again, with
`requires from + 32 <= size` that the test of `spanAvx2Least` in `spanFindByte` proves; it leaves the upper halves clean
(`vzeroupper` before each return). The threshold is a measurement on an i7-8700 of the full scan, against the 128-bit search: the 256-bit search,
which starts after the first vector, is level at about 160 bytes from `from`, ahead by 0.4 ns at 208 and by 1.2 ns (8%) at 320, and behind by 0.7
to 0.8 ns at 128 to 144 (its setup is a call, a vector built by one more instruction, and `vzeroupper`), so 192 is the first size from which every text
is no slower; it is paid only by a miss of the first vector, never by a hit there. The place of a match is `at + 1 + the bytes before it in the vector`
(`spanVectorPlace`), where the sum of `at + 1` needs no check, since `at` and 16 bytes lie in the text, and the other is the one checked sum. The interpreter has no vectors, and the parser's copy of the text does not use them
(`__Raw` is the runtime's alone), so each defines `strFindByte` as `strFindByteWords`, which reads the text a word at a time
(`readWord64`, one proven load and no bounds test a trip) and finds the byte by `(x - 0x01..) and not x and 0x80..` of the word
xor that byte spread over eight (`strZeroBytes`), where the lowest flag is always a byte that matches (a flag above a match can be a
byte one more, which only the lowest flag's being taken avoids). The last bytes past the whole words are the last word of the text
read again, with the bytes below the ones not yet looked at set to non-matching before the test; the index of a flag is
`trailingZeros(flags) / 8`. Both take the guarantee of `stringFind`'s dispatch as a `requires` clause
(`from + 16 <= text.byteLength()`), which
the call proves from `size - from >= strSearchLeast`, so neither guards a text of fewer bytes.

A `Character` is one grapheme cluster, written `'A'`, `'é'`, `'🎉'`, `'\''` or with a string's escapes but for `\{` and `\}`; a literal
that is not one cluster, or has an escape it does not know, is `E2016`, and a malformed or surrogate escape is `E1004`. The
quotes are read as maxon's one token is, by place: where an operand stands, a quoted word is a character, and where a label or
a test name does, it is that (`try 'x'.m()` calls a method of a character, as a `.` after the quote says, and `try 'x'` opens
a block). A literal that is the whole of an operand beside an integer is its code point (`cp - '0'`, `cp == '-'`, `'A' + 1`
is 66, a side of a `requires` or `invariant` clause, and a `match` arm on an integer), where its cluster is one code point: an
integer constant, so arithmetic over it folds and fits any integer type that holds the value (`E3005` where the type does not). It is also
its code point where an integer is expected by a `return`, an assignment, an element of a collection literal, or an argument that takes an element of
the collection a built-in is called on (`bytes.push('x')`), but not by an argument of any other function (`check.Mismatch`'s
`takesCodepoint`), as in maxon. In an operator with no integer beside it, or under a cast, a literal is a Character and no
number: negated (`-'a'`, `E2004`), beside a float (`'a' * 1.5`, `E2004`) or another Character (`'b' - 'a'`, `E3005`, and
`E3975` in a `requires` clause), and cast (`'a' as Codepoint`, `E3009`), so there the number is written, or
`c.codepoint()`; a Character that is no literal never
converts, and `'a' == "a"` is `E3005`. Characters are equal and ordered by their bytes, interpolate as their text (`{c:q}` in
single quotes), match by literal and by range (`'a' to 'z'`), and have `byteLength()`, `codepoint()`,
`asciiValue()` (`CharacterError.notAscii`), `equals`, and `bytes()` and `codepoints()`, views of a String of its bytes as maxon's are
of its `toString()`, which `"{c}"` is here (see "Where it differs from Maxon" in DIFFERENCES.md). `advanceBy(n)` (a `CodepointDelta`, `int(-1114111 to 1114111)`) steps through the scalar values, so the
surrogates are no step, and `Character.fromCodepoint(cp)` encodes one and panics, as maxon's does, on a surrogate, which a
`Codepoint` can name; `advanceBy` panics past the first or the last scalar value. `for c in 'a' to 'z'` (or `upto`), both bounds
literals, counts through the scalar values between them and gives each as a Character; with one integer bound the range is
of integers, the literal's code point. A Character is `Hashable`, `Equatable`, `Comparable` and `Cloneable` through the library's
`stdlib/core/Character.maxon` (this compiler's own, since the old compiler's declares the type that is built in here; its surrogate code points are `stdlib/text/character`), so it is a `Map` key, a `Set`
element and sorts; its hash is the hash of the String of its bytes, which for one held in its two words is one fold of the words. `String` has `charAt(index)`, the cluster at an index as a Character, and `containsCharacter(c)`.
maxon's `Ascii` was converted from maxon's library (`stdlib/text/ascii`), and so was its `CharacterSet` (`stdlib/text/characterset/CharacterSet.maxon`); both have graduated and are edited by hand now (see "Modules" in COMPILER.md).
Its predefined sets are static lets whose `Set` literal is built where they are read; the module that reads one makes the
instances the literal calls, since finding a module's instances follows a read of another module's constant to the calls of
its value, in its module (`ir.visitConstant`). What it reads is `unicodeGeneralCategory`, maxon's helper
`stdlib/text/generalcategory/unicodeCategory.maxon`, which reads the
General_Category of a code point through `__Builtins.ucdByteAt("__ucd_bmp", offset: cp)` and `__Builtins.ucdI64At("__ucd_supp", index: i)`
(see `__Builtins`), whose tables `tools/gen/unicode` writes from `DerivedGeneralCategory.txt` with the same bytes as maxon's
`ucd_bmp.bin` and `ucd_supp.bin`. maxon's `helpers/string/grapheme.maxon` (UAX #29: `graphemeBreakProperty`,
`isExtendedPictographic`, `findGraphemeEnd` and the rest) is converted to `stdlib/text/unicode/grapheme.maxon`;
the String built-ins count clusters with the runtime's own segmenter (`runtime/textops.maxon`), which gives the same answers. A Character is two words, laid out as a String is: one of 1 to 15
bytes holds them in its two words as every String of so few bytes does (see "The IR" in COMPILER.md), so its words are the words of the
String of its bytes, it owns nothing, its copy and drop are the two words, and making a String of it copies the words; a
longer one is a String of its bytes, a literal's in the executable's data or a box it owns. `runtime/characters.maxon`'s
entries read one as the String of its words.

`bytes()`, `codepoints()` and `utf16()` give maxon's views `ByteView`, `CodepointView` and `UTF16View`, whose elements are
a `Byte`, a `Codepoint` (`int(0 to 1114111)`) and a `CodeUnit16` (`int(0 to 65535)`). A view has `count()` and walks with
the iteration protocol (see "Iteration"): a `for` over it, or `createIterator()` and an iterator's `current()` and
`advance()` as maxon's. Unlike maxon's they are not lazy: a view and an iterator each hold a copy of the string, so
changing the string leaves them as they were. A view is no `Array`, as in maxon.

A `String` is walked by `for c in s` cluster by cluster, each a view of its bytes (see "Iteration"), and implements the
library's `Iterable with (String, StringIterator)` (`stdlib/core/String.maxon`, this compiler's own), so a type parameter
bound by `Iterable` and an `Iterable` interface value walk it too: its `createIterator()` gives a `StringIterator` that
holds a String cursor (`__StringCursor`, see "Borrowing values"): the String's two words, which it borrows and does not
copy, and where the cluster it is at starts and ends. `current()` lends that cluster as a view, as the loop does, and
`advance()` finds where the next one ends with `rt.str.graphemeBytePos`.

### The OS

The OS functions are maxon's stdlib, names, labels, results and errors, declared as static functions of built-in
records that have no fields (`maxon-bin/ast/builtins_library.tsv`), so a program calls them as maxon's does. The functions of
`File` and `Directory` that take or give a path, and `Process.executablePath()`, are the library's (`stdlib/system/file`,
`directory` and `process`), each over a `__Builtins` row that takes and gives the path's text as a String (`fileReadText`,
`directoryList`, `processExecutablePath` and the rest), and so are `Subprocess.run` and `runInDirectory`
(`stdlib/system/subprocess`) and `Debuggee.launch` (`stdlib/system/debuggee`), over rows that take the text of the
`Executable` (`subprocessRun`, `subprocessRunWithDeadline`, `subprocessRunInDirectory` and `debuggeeLaunch`, whose
`instead` names the library's form, `E3185` elsewhere):

| Call | Gives | Throws |
|---|---|---|
| `CommandLine.args()` | `Array with String`, the program's own name first. Under the interpreter the first word is the machine's executable path, as given by `Process.executablePath()` (COMPILER.md, "What a program sees"). | — |
| `Process.environmentVariable(name)` | `String` | `ProcessIntrospectionError.variableUnset` |
| `Process.setEnvironmentVariable(name, value:)`, `Process.removeEnvironmentVariable(name)` | —, this compiler's own, additions beyond the old compiler (the library's, `stdlib/system/environment`, over `__Builtins.osSetEnvironmentVariable` and `osRemoveEnvironmentVariable`, `rt.os.setEnvironmentVariable` and `rt.os.removeEnvironmentVariable`): a change of the process's own environment, as Go's `os.Setenv` and `os.Unsetenv`, which every later read and every child that inherits the environment sees: `SetEnvironmentVariableW` on Windows, and on Linux, macOS and WASI the runtime's own store of the environment under a lock (runtime/README.md, `environment.maxon`). The interpreter changes the run's own table of variables, which no other run and no process sees | `ProcessEnvironmentError`: `invalidName` (empty, or holding `=` or a NUL), `invalidValue` (holding a NUL), `changeFailed` (the host refused) |
| `Process.machineCpu()` | `Reading with MachineCpu`, this compiler's own, an addition beyond the old compiler (the library's, `stdlib/system/machinecpu`, over `__Builtins.machineCpu`, `rt.os.machineCpu`): the processor time of the whole machine since it started, summed over its processors, busy and idle in nanoseconds: `GetSystemTimes` on Windows, the first line of `/proc/stat` on Linux, and each processor's ticks of `host_processor_info` summed on macOS. The interpreter models it on its clock ("The interpreter" in COMPILER.md): one processor, idle while the clock skips to a timer because no thread can run and busy for the rest of the clock | — |
| `Process.executablePath()` | `FilePath`, the full path that the running executable's file has now (`QueryFullProcessImageNameW`, `/proc/self/exe`, or the kernel's record of the image on macOS, each checked against the image's own identity) | `ProcessIntrospectionError.pathUnavailable` |
| `Process.id()` | `Pid`, the running process's id (`GetCurrentProcessId`), a built-in `int(1 to 4294967295)`, an unsigned 32-bit number on Windows; Linux and macOS give none past 2147483647 | — |
| `Process.setExitCode(code)` | — (the process ends with the last code set in place of `main`'s; see "Where it differs from Maxon" in DIFFERENCES.md) | — |
| `Process.exit(code)` | — (never returns: the process ends at once with the code, nothing dropped and nothing else finishing; the ordinary end is a return from `main`; see "Where it differs from Maxon" in DIFFERENCES.md) | — |
| `Process.namespace()` | `String`, maxon's (over `__Builtins.processNamespace`): the name of the pid space the process belongs to, empty where the host cannot say: the machine's identity (`/etc/machine-id`, else `/var/lib/dbus/machine-id`, else `/proc/sys/kernel/random/boot_id`), `/` and the target of `/proc/self/ns/pid` on Linux, the platform UUID of `gethostuuid` on macOS, the `MachineGuid` of `HKLM\SOFTWARE\Microsoft\Cryptography` on Windows. The interpreter's machine is one pid space, named `maxon-interpreted` on every host | — |
| `Process.hostname()` | `String`, this compiler's own, an addition beyond the old compiler (the library's, over `__Builtins.hostname`, `rt.os.hostname`): the machine's name as Go's `os.Hostname` gives it, as UTF-8. On Linux the nodename of `uname` (`struct new_utsname`'s layout and the call are rows of `maxon-bin/backend/abi.tsv`) when it is not empty and under 64 bytes, else the first read of `/proc/sys/kernel/hostname` with its line feed dropped; on macOS `kern.hostname` (`sysctlbyname`, sized first, as Go's `syscall.Sysctl` does); on Windows `GetComputerNameExW` for `ComputerNamePhysicalDnsHostname`, asked once more with the size the first answer reported where it was `ERROR_MORE_DATA`, as the API's sizing protocol has it. The interpreter gives one name on every host, `maxon-interpreted` (see "The interpreter" in COMPILER.md) | `HostnameError.unavailable` where the host gives no name (the library's own enum, since the old compiler's `ProcessIntrospectionError` has the three cases that a `match` is the one the old compiler needs) |
| `Process.list()`, `Process.entry(pid)` | `ProcessEntryArray` and `ProcessEntry`, this compiler's own, additions beyond the old compiler (the library's, over `__Builtins.processList`, `rt.os.processList`, `stdlib/system/process/ProcessEntry.maxon`): the processes the host lists under a process id (the one it lists for the system itself under id 0 is left out), each with its id and its parent (`ProcessParent.child(pid)` or `ProcessParent.parentless`), as fields, and its name (`name()`, a `borrowed String` that views the one buffer the entries share, valid while the entry lives, so keeping it past the entry is `.clone()`), its start (`startTime()`, `Reading with Timestamp`, in UTC), its processor time (`cpu()`, `Reading with CpuTime`) and its resident memory (`resident()`, `Reading with ByteCount`) as functions that read the buffer when asked, a figure the host did not give being `unsupported` or, for the times and the memory of a process kept from this user, `denied`, and never 0. One buffer, whose room the library asks the runtime for with a capacity of 0 (`ProcessListing.roomAsked`: no enumeration, and the library keeps no size of its own, since the runtime outlives a call) and lists in, so that a listing is one enumeration of the host in a buffer of about the size it fills (the room of the last listing and a quarter more: about 20 KiB at 65 processes on WSL, where the zero fill of a 512 KiB buffer alone costs 11-13 us) and, where the runtime reports it needs more, again with the size it reported and a quarter more for the processes started since, for as long as the processes outgrow the room (that is the runtime's sizing protocol, and the loop ends at the first ask that fits: only a failure of the row itself is `failed`); the time of a call is the host's enumeration, not the library's, which added under 0.15 ms at 217 and at 498 processes on x64 Windows, where `NtQuerySystemInformation(SystemProcessInformation)` alone takes 694 us for 217 processes (2607 threads) and about 1.6 ms for 498 (4007 threads, 644,816 bytes), the thread count being what drives it, and the runtime asks it once for each listing, with the room the last listing needed and a quarter more (`schedProcessKernelBytesOffset`, a megabyte before the first, grown to what it reports and a quarter more and asked again where the count has grown between two calls: 301 listings of 221, 498 and 794 processes were 301 kernel calls each); `__Builtins.processList` called with a capacity of 0 enumerates nothing and answers the room to list with, the bytes the last listing needed and a quarter more (`schedProcessListBytesOffset`) or 512 KiB before the first; the buffer and the one string of it that the names are viewed from are frozen once, and every entry holds a share of that frozen value (`share`, so an entry, and a `.clone()` of one, stays good after the list and the other entries are gone) and the offset of its record: a listing allocates one small record for each process and a few boxes besides, no name is copied and no `Reading` is built until it is asked for (`tests/run/the-library-process-list-gives-this-process-and-its-parent.maxon` holds the count to the processes and sixteen). The start is converted by host: a Windows FILETIME since 1601, macOS's microseconds since 1970, and on Linux the clock ticks of `/proc/<pid>/stat` since boot added to the boot time, which the clock minus the uptime (`CLOCK_BOOTTIME`, as the kernel counts the ticks) gives. `entry` is a listing and a search by id: no second listing path to keep right. The interpreter halts on the row (`hostProcesses`), so a program that lists is `// native-only: hostProcesses` | `ProcessError.notFound` for an id that no process has, `ProcessError.failed` where the host cannot list |
| `Process.open(pid)`, `ProcessEntry.open()`, `ProcessIdentity.open()` | `ProcessHandle`, this compiler's own, additions beyond the old compiler (the library's, over `__Builtins.processOpen`, `processDetails` and `processClose`, `rt.os.processOpen`, `stdlib/system/process/ProcessHandle.maxon`): the process of an id, opened, and linear (`close()` ends it, `E3919` where it is left open). A process that this program started is opened where it starts, so its id is certainly its own: `Configuration.runDetached()` gives the child's handle, and `StreamingSubprocess.openProcess()` opens a child by the identity its spawn kept. `identity()` of a handle, and of a `ProcessEntry`, is a `ProcessIdentity` (`stdlib/system/process/ProcessIdentity.maxon`, an addition beyond the old compiler): the id and the host's raw key of the start, its text `<pid>@<start>`, which a child prints and a parent reads (`ProcessIdentity.fromString`) to `open()` that process alone (`notFound` once it has ended), `hasEnded()` or `waitExit(deadline)` it; a bare id answers nothing exact about a process the program does not hold. `details()` is a `ProcessDetails` read fresh at each call (`startTime`, `cpu`, `resident`, `peakResident`, `virtualSize`, `peakCommit`, `owner` as `uid(id)` or `sid(text)`, `path`, each a `Reading` that keeps why a figure is absent: `ended`, `denied` or `unsupported`, never 0) and `hasEnded()` says whether the process has ended; `entry.open()` holds the open to the start the listing gave, so an id taken by another process since is `notFound`. On Windows the handle is `OpenProcess` with `PROCESS_QUERY_LIMITED_INFORMATION` and `SYNCHRONIZE` (it pins the process object), on Linux a pidfd where the kernel has `pidfd_open` with the start time of `/proc/<pid>/stat` as the identity, on macOS the unique id of `PROC_PIDUNIQIDENTIFIERINFO` (flavor 17 of `proc_pidinfo`, which libproc's private header declares and the public SDK does not; nothing pins an id there, so a window of microseconds remains between the open's checks and a later read). The interpreter opens the program's own process alone (its id is 1000 in the root's run and a child's from 1001): `Process.open(Process.id())` opens it, with the start of the calendar's first second, and the open of another id halts at its row, as does `details()` (`hostProcesses`), so a program that opens another process is `// native-only: hostProcesses` | `ProcessError.notFound` (no process of the id, or none that started at the entry's start), `ProcessError.notPermitted` (the host does not let this user open it: another user's or a protected process on Windows; on Linux and macOS any process whose identity reads opens, and the refusal comes at the signal), `ProcessError.failed` (the open or the read failed, or a wait was cancelled), `ProcessError.unsupported` (`waitExit` and `notifyExit`: a process that still runs on a host that cannot be told of its end, or whose event queue refuses the wait its entry; `signal`: a signal the host has no number for) |
| `ProcessHandle.waitExit(deadline)` | `ProcessWait`, this compiler's own, an addition beyond the old compiler (the library's, over `__Builtins.processWait` and `processExitStatus`, `rt.os.processWait`, `stdlib/system/process/ProcessHandle.maxon`): parks the green thread until the open process has ended (`ended(status)`, a `Reading with TerminationStatus`: Windows gives it for any process, and on Linux and macOS it is `unsupported` for every process, this program's own children included) or the deadline (`WaitDeadline`, which ends nothing) has passed (`stillRunning`); `StreamingSubprocess` has `details()`, `hasEnded()` and `waitExit(deadline)` over the open process it holds for its child, the status being had on every host. The interpreter halts on the rows (`hostProcesses`), so a program that waits for a process is `// native-only: hostProcesses` | `ProcessError.unsupported`, `ProcessError.failed` |
| `ProcessHandle.notifyExit(message)` | `ExitWatch`, this compiler's own, an addition beyond the old compiler (the library's, over `__Builtins.processNotify` and `processNotifyCancel`, `rt.os.processNotify`, `stdlib/system/process/ProcessHandle.maxon`): arms the process with a `services.PostedMessage` that the runtime posts to its service once when the process has ended (at once where it had), as `Timer.notifyAfter` posts one when its time is up; the linear `ExitWatch`'s `cancel()` answers `true` where the message was dropped and `false` where it had started. A watch costs one parked green thread of the runtime, which a `Timer` does not (the host must be asked before every park and after every wake); `StreamingSubprocess.notifyExit(message)` is the same over the child's open process. The interpreter halts on the rows (`hostProcesses`), so a program that arms a watch is `// native-only: hostProcesses` | `ProcessError.unsupported` (a process that still runs on a host that cannot be told of its end, or whose event queue refuses the watch its entry) |
| `ProcessHandle.kill()`, `signal(Signal)`, `killTree()` | `Signal`, `SignalNumber`, `TreeEnd` and `TreeLeft`, this compiler's own, additions beyond the old compiler, which has no handle of a process that is not its child: **a departure from maxon, the library ends or signals any process the user may open** (over `__Builtins.processSignal` and `processEndTree`, `rt.os.processSignalOpen` and `rt.os.processEndTree`, `stdlib/system/process/ProcessHandle.maxon` and `Signal.maxon`): `kill()` is `signal(Signal.kill)` (the exit code 1 on Windows, SIGKILL elsewhere); `Signal` has `number()` and `fromNumber(raw)` per host (Windows: `kill` alone); `killTree()` gives `ended` or `left` (`survived`, `refused(osError)` or `unconfirmed(reason)`) (`notPermitted` where the root's end was refused), where on Linux and macOS `ended` means every process FOUND was ended and not that no descendant remains (on Linux a re-parented grandchild outside the root's process group is left, but under the child of a run of a Maxon program, whose reaper keeps it, where it is of the root's session; on macOS every descendant outside the group the root leads is left (for the child of a run of this program, which leads none, its run's group, while the run's anchor holds it, a zombie too), every member of a group the root leads is ended, a process placed in it that does not descend from the root included, and a tree whose root has ended is `notFound`), and on Windows the orphans of an ended root are found and a detached descendant, which leads a job of its own, is left, as on Linux and macOS. `StreamingSubprocess.kill()` and `signal(Signal)` are the same over the child's open process. The interpreter runs a signal to the machine's own process: a signal that a watch takes is delivered to the watch, and any other has the system's default action (the program ends, as a child that a signal ended, or the signal is dropped where the system ignores it), and one whose default action the runtime keeps for itself halts at its row (`signal`); a program that signals or ends the tree of another process is `// native-only: hostProcesses` | `ProcessError.notFound` (the process has ended, or its id was taken), `ProcessError.notPermitted` (the signal is refused to this user, on macOS too: another user's process, `launchd` among them, opens and its signal is refused; also `killTree`'s refused root), `ProcessError.unsupported` (a signal the host has no number for), `ProcessError.failed` |
| `InterruptWatch.watch(signals)` | `InterruptWatch`, this compiler's own, an addition beyond the old compiler, Go's `signal.Notify` (the library's, over `__Builtins.interruptWatch`, `rt.os.interruptWatch`, `stdlib/system/process/InterruptWatch.maxon`): a linear watch (`cancel()` ends it, `E3919` where it is left) from which each signal of the set that comes is a pending signal instead of its default action; a signal named twice is watched once, and a set of no signals panics, a programming error. On Windows `interrupt` is Ctrl-C and Ctrl-Break, and `terminate` is what Go's `Notify` calls SIGTERM: the close of the console always, and a logoff or a shutdown where the system delivers one to the program, which it does to a service and not to an interactive console program (nor to one whose process loaded user32 or gdi32). The interpreter runs the watches of signals that the program sends itself, and a program whose signal comes from outside it (a console) waits in the deadlock the interpreter reports, as a signal a child sends its parent halts at the row (`hostProcesses`) | `InterruptError.notSubscribable(signal)` (`kill` or `stop`), `InterruptError.unsupported(signal)` (a signal the host never gives a program: on Windows all but `interrupt` and `terminate`), naming the first refused in the set's order |
| `InterruptWatch.notify(signals, message)` | `InterruptWatch`, as `watch`, armed with a `services.PostedMessage` that the runtime posts to its service once, when a signal of the set comes (at once where one is pending) | as `watch`, with the message dropped, never handled |
| `w.next(deadline)`, `w.take()` | `Reading with Signal`, `Signals`, this compiler's own (over `__Builtins.interruptNext` and `interruptTake`): `next` parks until a signal is pending and takes the lowest (`value(signal)`), or gives `ended` where the deadline passed first and where the coroutine was cancelled, which a `Reading` cannot tell apart; `take` takes every pending signal, the lowest number first, without waiting | — |
| `w.rearm(message)`, `w.cancel()` | —, `Signals`: arm the watch with a fresh posted message, posted at once where a signal is pending (one it was armed with, or posted and not started, is dropped); end the watch, Go's `Stop`, and give the signals that came and were never taken, the lowest number first, after which nothing is given to it or posted by it, the last watch of a signal giving the signal its found action back (over `__Builtins.interruptRearm` and `interruptCancel`) | — |
| `InterruptAlarm.start(signals)`, `spawn InterruptAlarm.create(watch)` | `InterruptAlarm.owner`, this compiler's own, an addition beyond the old compiler (`stdlib/system/process/InterruptAlarm.maxon`; `create(watch)` itself gives the alarm's state, `Self`, over a watch the program made, which the `spawn` starts, and `start(signals)` is that spawn over a new watch): a library service over a watch armed with its own message, whose messages `whenSignalled()` (a deferred reply of the lowest pending signal, or of the next to come, every request waiting answered) and `take()` a program sends through its handle; its end (the owner's `stop()`) cancels the watch and answers a request still waiting with the lowest signal that came before the cancel, or fails it with `serviceStopped` where none came | `start`: as `watch`, nothing started |
| `Process.endDescendants()` | `DescendantProcessArray`, maxon's (over `__Builtins.processEndDescendants`, `runtime/Process.maxon`): ends every live descendant of the process, detached ones included and the workers of its own open foreign libraries left out, waits until each has ended (at most five seconds after the kills, past which it throws `DescendantsEndError.survived` with the id of the first that had not; `unlisted` where the host could not list every descendant; `unfinished` where its bound, five seconds to its first kills and five more from them, passed before it was done with none it found still running; its last look taken only when no start of the process is on its way) and answers each as a `DescendantProcess` (`pid`, and `name`, the host's name of its executable with each byte outside printable ASCII a `?`). A program that calls it tracks its descendants from its start, decided before `main` runs as maxon arms it at bring-up: Linux makes it the subreaper of its orphans (`PR_SET_CHILD_SUBREAPER`), Windows puts it in a job that nothing it starts can leave, with one inside it that a detached child breaks away from; macOS finds the live members of the process groups it holds and nothing else (a group that a child it started and has not reaped leads, a run's anchor among them, which holds its group as a zombie while a member lives), so a process that leaves its group (a detach) is found while this process is its parent and not once its parent has ended, and the child of another Maxon program's run, in the group of that run's anchor, is never found: the anchor ends it when that program ends. Any other program that starts a child tracks them where its environment holds `MAXON_TRACK_DESCENDANTS=A<token>`, and one that starts none does nothing for it at start (the link leaves the decision out), turns the `A` into a `D` for its children, and when main and everything it started have finished, ends what it left running and writes `@@maxon-spec@@!<pid> <name>\t<token>` of each to standard error, as maxon's harness gate does | — |
| `Process.setPriority(level)` | sets the process's scheduling priority to a `ProcessPriority`, `idle`, `background`, `normal` or `high`, the same on every host: Windows' priority classes IDLE (0x40), BELOW_NORMAL (0x4000), NORMAL (0x20) and ABOVE_NORMAL (0x8000), and nice values 19, 10, 0 and -10 on Linux and macOS (no realtime or high class). It throws `ProcessPriorityError`: `notPermitted` where the host refuses it for want of privilege (on Linux and macOS a level above the process's own, so a process that lowered itself rises again only with privilege), `refused` for any other refusal, and `unsettled` on Linux where threads kept starting through eight walks of `/proc/self/task`; nothing is substituted for a refused level. On Linux, which keeps a nice value for each thread (`setpriority(PRIO_PROCESS, 0)` sets the calling thread's alone, Go's `syscall.Setpriority`), the calling thread is set first, so that a refusal for want of privilege changes nothing, then every thread the directory lists, walk after walk until one finds every thread at the level; macOS keeps the nice value for the process, Windows the class. The interpreter keeps one level for its machine's process, starting at nice 0 or the normal class, and rules as an unprivileged process is ruled: a level is clamped to the host's range before it is compared and a rise is `notPermitted` on Linux and macOS, where Windows takes any class it defines, realtime as high, and refuses any other value (`refused`); `unsettled` never occurs there | — |
| `Process.priority()` | `PriorityReading`: `level(priority)` where the host's value is one of the levels, or `other(raw)` with the host's raw value (a priority class, or a nice value), never a nearest level | — |
| `Clock.nowNanos()` | `InstantNanos`, the monotonic clock in nanoseconds; only differences of two readings mean anything (see "Where it differs from Maxon" in DIFFERENCES.md). The library's `stdlib/system/clock` extends `Clock` with maxon's `nowMs`, `osTickMs`, `threadCpuTicks`, `elapsedMs`, `elapsedNanos` and `remainingMs`, and declares `WallClock` and `CivilDate` | — |
| `Scheduler.processorCount()` | `WorkerCount` (a count from 1, which implements `Count` and is what a parallel loop's `has workers` clause takes), the workers the runtime runs behaviours on: `MAXON_MAX_PROCS` when it holds a count, else the processors available to the process (see "Where it differs from Maxon" in DIFFERENCES.md); maxon's `SchedulerProcessorCount` is the same unsigned 64-bit integer; the interpreter has one worker and answers 1 | — |
| `Scheduler.quiesce()` | `Count` (maxon's `GreenThreadCount`): parks the calling green thread until every other processor is idle with no timer, event or blocking call pending, and gives how many green threads and behaviours are left live; a second waiter ends the program with the runtime abort 123 (see the `Scheduler` bullet of "Where it differs from Maxon") | — |
| `Scheduler.counters()` | `SchedulerCounters`, maxon's: the scheduler's counts of its events (`steals`, `retakes`, `syscalls`, `preempts`, `parkWakes`, `netpollBlocks`, `idleProcessors`, ...), each a `SchedulerEventCount` read on its own; asking runs the scheduler (see "Main with or without the scheduler" in COMPILER.md and the `Scheduler` bullet of "Where it differs from Maxon") | — |
| `FilePath.from(path)` | `FilePath`, with `/` made `\` | `FilePathError.invalidCharacter` for a NUL on every host, and on Windows for any other control character or one of `<>"\|?*` |
| `path.toString()` | `String` | — |
| `File.readText(path)` | `String` | `FileAccessError` |
| `File.readBinary(path)` | `Array with Byte`, the whole content of the file, read as `readText` reads it (the same system calls; the bytes are copied from the read buffer to the array) | `FileAccessError` |
| `File.writeText(path, content: s)`, `File.writeBinary(path, content: bytes)`, each with an optional `mode: FilePermission` | — (an existing file is truncated in place and keeps its mode) | `FileWriteError` |
| `File.replace(path, content: bytes, guarantee: FileGuarantee.atomic, sweep: BesideSweep.byWriter)`, the guarantee `atomic` or `durable` and the sweep `byWriter` or `byDirectoryOwner` | — (creates a missing file or replaces an existing one in a single rename, taking an `ArrayView with Byte`) | `FileReplaceError` |
| `File.createText(path, content: s)` | — (maxon's, the library's (`stdlib/system/file/File.maxon`), over `FileWriter.openNew` and `writeAllText`: makes a file that must not be there, in one step, `CreateFileW` with `CREATE_NEW` and `FILE_FLAG_OPEN_REPARSE_POINT`, `open` with `O_CREAT \| O_EXCL`; one that is there, a symbolic link whose target is gone among them, fails `alreadyExists` and is left as it was; a write that fails after the file was made deletes it, and the error is the write's, or `partialFileLeft` when that delete fails too and not as `notFound`); the interpreter runs it (see "The interpreter" in COMPILER.md) | `FileWriteError` |
| `File.openRead(path)` | `FileStreamReader`, maxon's `stream.StreamReader with FileSource` (`stdlib/system/file`): lines, exact counts of bytes and the rest of the file, read as the file's reads are (see "An open file", below); it is ended with `reader.source.close()` | `FileAccessError` |
| `FileWriter.open(path)` and `FileWriter.openNew(path)`, each with an optional `mode: FilePermission` | `FileWriter` for writing bytes. `openNew` refuses an existing file with `alreadyExists`. `write(bytes)` writes all the bytes. `close()`, `writeAll(bytes)` and `writeAllText(s)` end the writer. `FileSink.over(writer)` is a `stream.ByteSink` over it: `writeBytes(view)`, `finish()`, which gives the writer back, and `abandon()`, which closes the file and leaves it as it stands. | `FileWriteError` |
| `File.rename(from, to: dest)` | — (what is at `dest` is replaced) | `FileRenameError` |
| `File.renameNew(from, to: dest)` | — (maxon's: `dest` must not be there, and the check is the system's own, so of two renames onto one path exactly one wins; where the move is a link and an unlink, a file that another program puts at `from` in between is removed: `renameat2` with `RENAME_NOREPLACE` on Linux, which a file system without the flag (`EINVAL`) or a kernel without the call (`ENOSYS`) does as `linkat` and an `unlink` of the source; `renamex_np` with `RENAME_EXCL` on macOS, which a file system without the flag (`ENOTSUP` or `EINVAL`) does as `link` and an `unlink`; a directory takes no second name, so where the link is refused its move answers as the refused rename, `failed`, which a directory moved below itself is too; `MoveFileExW` without `MOVEFILE_REPLACE_EXISTING`, written through, on Windows; the interpreter checks that nothing is at `dest` and renames, as it makes a file that must not be there) | `FileRenameError`, `alreadyExists` where `dest` is there |
| `path.resolvedPhysically()` | `FilePath`, maxon's (`stdlib/system/filepath/FilePath.maxon`, over the library's `__ManagedDirectory.resolve` and `__Builtins.directoryResolve`): the path the file system names the file by, every link followed, every `..` taken against the directory reached and a relative path against the working directory. On macOS the system is asked for the path without the file being opened (`getattrlist` with `ATTR_CMN_FULLPATH`), so a FIFO is named without a writer and a file that may not be read is named, a relative path once the working directory has been read; on Windows it is opened for naming alone and its handle asked: `CreateFileW` with no access and `GetFinalPathNameByHandleW`, whose `\\?\` is dropped (a share comes back `\\server\share\...`, a volume with no drive letter throws `failed`); on Linux the path is walked name by name as Go's `filepath.EvalSymlinks` walks it, with no `/proc`, at most 255 links followed; the interpreter runs it over its machine's files, following links and returning the path of the entry reached from the root with `.` and `..` walked (and `\\?\` before it on Windows) | `PathResolveError`: `notFound` for a path that names nothing (or runs through a file), `accessDenied`, `failed` |
| `File.createHardLink(path, existing: source)` | — (give the file at `source` a second name on its volume, following a symbolic link at `source` and leaving any entry at `path` untouched. Linux and macOS use `linkat` with `AT_SYMLINK_FOLLOW`, Windows `NtSetInformationFile` on the followed handle) | `FileHardLinkError`, `alreadyExists` for a taken name |
| `File.isSameFile(first, second: other)` | `bool` (compare the identities of the files or directories with both open, following symbolic links and junctions. Linux and macOS compare device and inode. Windows compares volume and 128-bit file ID, falling back to the older volume and file index for both handles when needed) | `FileAccessError`, including `notFound` for a missing entry or a dangling link |
| `File.delete(path)` | — (removes one name of a file, leaving its other hard links intact. A symbolic link, even a dangling one, or a junction, is refused, `isLink`, and a directory, and on Windows one that a volume is mounted in, `isDirectory`; a path that ends in a separator makes no delete call, only a look with every link followed, a directory there `isDirectory` and anything else `notFound`; a read-only file is deleted; on Windows the runtime opens the entry itself for deletion, judges that handle and disposes through it, `NtSetInformationFile`, and a file that a process maps as its image, one that runs or one that has just ended, is refused `busy`: its disposition is `STATUS_CANNOT_DELETE`; a look and then `unlinkat` elsewhere, so a link put there in between is removed, never what it leads to) | `FileDeleteError` |
| `Directory.delete(path)` | — (removes an empty directory: one that still holds an entry is refused, `notEmpty`, one another process holds `busy`, a file `notADirectory`, a link of any kind `isLink`, on Windows a directory that a volume is mounted in `deleteFailed`, and a path through a file `notFound`; the separators that end the path are cut before the call, so no link there is followed, and where the entry before them is no directory a look with every link followed answers, a directory there `deleteFailed` and anything else `notFound`; on Windows the entry itself is opened and judged as for `File.delete`; `unlinkat` with `AT_REMOVEDIR` on Linux and macOS; the interpreter removes the directory from its machine's files) | `DirectoryDeleteError` |
| `File.info(path)` | `FileInfo`: `size` (maxon's `FileSize`), `modifiedTime` and `accessedTime` (a `Timestamp`, here a record of whole Unix seconds and the nanoseconds past them as the file system gives them, a whole second or more of which Linux and macOS carry into the seconds: Windows' multiples of 100, see "Where it differs from Maxon" in DIFFERENCES.md), `createdTime` (a `FileCreatedTime`, a built-in union of `time(value Timestamp)` and `notReported`, since not every system records when a file was made), `isDirectory`, `isReadOnly`; `createdTime` is `time` of the file's creation time on Windows and of `st_birthtime` on macOS, and on Linux of `stx_btime` from `statx` with `STATX_BTIME`, or `notReported` when `stx_mask` lacks the bit (a file system that records none, such as procfs, sysfs and WSL's `/mnt/c` and the like) or the kernel has no `statx`: the inode change time (`st_ctime`) is never given in its place, and the rest of the `FileInfo` is read from `newfstatat` as before, and the interpreter gives what the host does, its times the host file system's and not the interpreter's clock (COMPILER.md, "The interpreter"); `FileSize` is a built-in alias of `int(0 to u64.max)`, as `Count` is, but a type of its own (a `Count` is cast to one with `as`), `Timestamp` a built-in record (`seconds UnixSeconds`, a signed word, and `nanos NanosOfSecond`, 0 to 999,999,999; `stdlib/core/Timestamp.maxon` and `stdlib/system/clock`), and the library's `stdlib/system/file` gives `FileInfo` maxon's `FileInfo.create(size, modifiedTime:, createdTime:, accessedTime:, isDirectory:, isReadOnly:)`, whose `createdTime` is a `FileCreatedTime`; every field is of what a symbolic link or a junction names, as `stat` gives it on Linux and macOS, and is read from the file or directory itself, never from its parent directory's record of it (which NTFS brings up to date only when the directory is next opened), so a directory's modified time moves as soon as an entry is added or removed and a file still being written has the size written: on Windows `GetFileAttributesExW`, and for a link the file it names opened with no access asked (`CreateFileW`, backup semantics), so that a file another process holds open is no failure, and `GetFileInformationByHandle`; a reparse point that is no link is reported as itself, and a system paging file, which refuses even a read of its attributes, by its directory's record (`FindFirstFileW`), as Go's `os.Stat` does | `FileAccessError` |
| `File.mode(path)`, `File.linkMode(path)` | `FileMode` (library, `stdlib/system/file`): `kind`, a `FileKind` (`regular`, `directory`, `symbolicLink`, `namedPipe`, `socket`, `device`, `characterDevice`, `irregular`, `junction`), and `permissions`, a `FilePermissions` union of `bits(value PermissionBits)`, the twelve bits of a POSIX mode, and `notReported`, which Windows gives, having none (its read-only attribute is `FileInfo.isReadOnly`); `mode` follows a link as Go's `os.Stat` does and `linkMode` reads the link itself as `os.Lstat` does: `newfstatat` with and without `AT_SYMLINK_NOFOLLOW` on Linux, `stat` and `lstat` on macOS, and on Windows by one stat that copies Go's (`os/stat_windows.go`): `GetFileAttributesExW`, which answers for a drive's root too, and for a reparse point the file opened by itself (`CreateFileW`, `GetFileType` for a pipe or a character device, `GetFileInformationByHandle`, and its tag by `GetFileInformationByHandleEx`), which `mode` opens again, followed, where the tag is a link's: a symbolic link's tag is `symbolicLink`, a Unix socket's `socket`, a deduplicated file stays regular, a mount point's is `junction`, but `irregular` where its substitute name, read by `FSCTL_GET_REPARSE_POINT`, is exactly a volume's root by GUID (`\??\Volume{…}\`), a volume mounted in the directory, a file of any other tag or a link of one is `irregular`, as Go 1.23's are, and a directory of any other tag is a `directory`; both read the word of the library-tier row `__Builtins.fileModeWord(path, followLinks)` (`rt.os.fileMode`); the interpreter asks the host's | `FileAccessError` |
| `Link.create(path, target: text, directoryIfMissing: b)` | — (a symbolic link that holds the text: `symlinkat` on Linux and macOS; on Windows an entry made with `NtCreateFile`, of a directory where the target names one as the link is made, or where `directoryIfMissing` is set and nothing is found there, and given its reparse data by `FSCTL_SET_REPARSE_POINT` through its handle, each `/` of the text written `\`; where that is refused the entry is deleted through the handle) | `LinkCreateError` (`notFound`, `accessDenied`, `alreadyExists`, `unsupported`, `notPermitted`, `invalidTarget`, `failed`) |
| `Link.createJunction(path, target: directory)` | — (on Windows a directory with the reparse data of a mount point, whose substitute name is `\??\` and the directory's full path as `GetFullPathNameW` gives it; `invalidTarget` for a path that is not full, one of a share or of a drive's letter that `GetDriveTypeW` says is remote, one that names an entry and no directory, and the root of a volume by GUID, before anything is made; `unsupported` on Linux and macOS; in the interpreter a node of a Windows machine) | `LinkCreateError` |
| `Link.target(path)` | `String`: the text a link holds, as Go's `os.Readlink` reads it (`readlinkat`, `readlink`; on Windows `FSCTL_GET_REPARSE_POINT`'s substitute name of a symbolic link or a junction, a relative link's as it is and an absolute one's as a path that can be opened, without the object manager's `\??\`, `\??\UNC\` becoming `\\` and `\??\Volume{` becoming `\\?\Volume{`; a volume mounted in a directory is `notALink`, and a link of any other tag, which holds no text, `failed`); a path that ends in a separator makes no call for the link, only a look at the path without its last separators, every link followed: a directory there is `notALink`, anything else `notFound` | `LinkError` (`notFound`, `accessDenied`, `notALink`, `busy`, `failed`) |
| `Link.exists(path)` | `bool`: whether the entry itself is a link (`lstat`'s kind, and on Windows the class that `File.linkMode`'s stat gives it); false with no call for a path that ends in a separator | — |
| `Link.delete(path)` | — (the link goes and what it leads to stays: on Windows the entry is opened for deletion, judged and disposed through one handle, as `File.delete` does; on Linux and macOS a look, then `unlinkat`; a path that ends in a separator is answered as by `Link.target`, and nothing is deleted) | `LinkError` |
| `File.setTimes(path, accessedTime: t, modifiedTime: t)` | sets the times a file was last read and last written, to the nanosecond where the file system keeps it, as `FileInfo` gives them back, as Go's `os.Chtimes` does (maxon has no such call), of what a symbolic link names and of a directory too: `utimensat` on Linux and on macOS, and on Windows the file opened for `FILE_WRITE_ATTRIBUTES` (`CreateFileW`, with backup semantics) and `SetFileTime`, which keeps 100 ns and leaves the creation time as it is; a `Timestamp` that `Timestamp.unixNanos()` would refuse (more than about 292 years from 1970) fails `failed` before the system is asked, the same on every system and in the interpreter (the lowering checks it), and a time inside that range goes to the system, which keeps what its file system holds (a `FILETIME` fails `failed` too, an old file system that stops at 2038 answers as it does); the interpreter runs it through the host's `File.setTimes` | `FileAccessError` |
| `Directory.isDirectory(path)` | `bool` | — |
| `Directory.createAll(path)` | — (the directory and the parents it is missing are made, as Go's `os.MkdirAll` does; `__Builtins.directoryCreate`, the one exclusive `mkdir` it is made of, is the library tiers' alone, `E3185` elsewhere) | `DirectoryCreateError` |
| `Directory.createTemporary(pattern, parent: p)` | `FilePath`, a new directory in `p` (default `Directory.temporary()`) named by the pattern, as Go's `os.MkdirTemp` does | `TemporaryDirectoryError` |
| `Directory.currentPath()` | `FilePath`, the working directory | `PathResolveError`: `notFound` for one that has been removed, `accessDenied`, `failed` |
| `Directory.list(path, endingIn: suffix)` | `Array with FilePath`, each the path joined to an entry's name (no `.` or `..`); with `endingIn`, only the entries whose names end in it, byte for byte, which the runtime leaves out before it makes their strings | `DirectoryListError` |
| `Subprocess.run(executable, arguments: args, deadline: d)` | `MxCollectedOutput`: `status`, `succeeded()`, `stdout`, `stderr`; `d` is a `WaitDeadlineMs`, at least 1, and a child still running when it passes is terminated | `SubprocessError`, `timeout` for the deadline |
| `Subprocess.runInDirectory(executable, arguments: args, directory: p, deadline: d)` | as `run`, the child starting in the directory `p`, relative to the caller's working directory: maxon's `run` with `workingDirectory: WorkingDirectory.at(p)` | `SubprocessError`, `spawnFailed` for a directory the child cannot start in |
| `Scheduler.pinToMachine()`, `Scheduler.unpinFromMachine()` | `Bool`, and —: maxon's, Go's `LockOSThread` and `UnlockOSThread`. The calling green thread runs only on the thread running it now, and that thread runs no other green thread, until as many unpins as pins; a green thread that finishes pinned ends its thread, so that no other green thread meets what it changed of that thread (`main`'s own thread runs no other green thread and ends with the process), and an unpin with no pin is maxon's fatal error (`fatal error: a machine pin was released by a green thread that holds none`, exit code 2, `runtimeFatal`). A pin answers whether there is a machine to pin to, which in a program without the scheduler is its one thread, whose pins the link's single-thread forms count (see "Main with or without the scheduler" in COMPILER.md); the interpreter runs one machine, so a pin there holds trivially, and it counts each thread's pins for the depth and the fatal error | — |
| `Debuggee.launch(executable, arguments: args, outputToError: b)` | `Count`, the process id of the program started as the caller's debuggee (`DEBUG_ONLY_THIS_PROCESS`), its standard input the caller's and its output the caller's own or, with `b`, the caller's error, as its error is | `SubprocessError` |

- **Atomic file replacement.** `File.replace` writes a temporary file beside its destination. A single rename gives
  readers the whole old file or the whole new file. Use `text.toByteArray()` for text. `FileGuarantee.durable` also
  syncs the file before closing it and the parent directory after the rename on Unix. Windows flushes the file
  before closing it and requests a write-through rename. `FileReplaceError.unwritten` and `unrenamed` leave the
  target unchanged. `publishedUnsynced` means the new content is in place and may not survive a loss of power.
  `sweep:` says who removes the temporary files that a killed writer left (`BesideSweep`).
  See `FileGuarantee` in STDLIB_REFERENCE.md for permissions, cleanup and file system requirements.
- **An open file is a linear value.** A `FileWriter`, a `FileSource` and a reader over one hold the library's
  `__ManagedFile`, which has no copy and no drop, so neither has any (see "Ownership": Destructors): every path that
  opens one ends it with one of its destructors, a close or one of the writes that close, or moves it on, and leaving it
  open is `E3919`. Nothing closes a file that the program does not close. A close throws what the system's close reports
  (`FileWriteError.failed`, `FileAccessError.failed`), and the file is closed whether or not it throws. A failure after the
  open must end the file before it goes on, so two writes and a close are written:

  <!-- within:
  function writeBoth(path FilePath, first ByteArray, second ByteArray) throws FileWriteError
  	...
  end 'writeBoth'
  -->
  ```maxon fragment
  var writer = try FileWriter.open(path)
  try writer.write(first) otherwise (e) 'first'
  	try writer.close() otherwise ignore
  	throw e
  end 'first'
  try writer.write(second) otherwise (e) 'second'
  	try writer.close() otherwise ignore
  	throw e
  end 'second'
  try writer.close()
  ```

  where a handler's close drops its own error so that the write's is the one thrown, and the last close's error is the
  caller's. One write and a close is `writeAll`, or `writeAllText`, which end the writer either way. A `FileWriter` has a
  `sync()` too, which forces what it has written to the device and throws `FileWriteError.failed` where the system refuses or
  fails it, the writer left open (see "Where it differs from Maxon" in DIFFERENCES.md, a file's sync). The library's page reservations and the rights of Mach ports
  (`__ManagedPages`, `__ManagedHandle`) are not linear: their last owner's drop releases them, as maxon's does, because their
  release cannot fail (a file's close reports what the system says). Nor is the table of the threads that a debugger holds stopped
  (`__ManagedHeldThreads`), whose release, and the drop of a `DebugPort` or a `MachTask` that was not closed, lets every one of them go: a
  resume through a reference of the table's own on Windows and macOS, and on Linux a detach, or the kill of the process of a
  thread it cannot detach (with a line on standard error), then the lift of the MachinePin the table took over by token, as
  maxon's seized table does. On Linux that table is bound to the green thread that opened it, so no send, coroutine or closure
  takes a value that holds it (`E3217`, see "Where it differs from Maxon" in DIFFERENCES.md), and its drop runs on that green
  thread.
- **A shared segment is released by its drop.** `SharedSegment` (`stdlib/system/sharedmemory`, maxon's `SharedMemory.maxon`)
  is a noncopyable record with no `close()`: it holds its mapping in a `__ManagedSegment` (`managedSegment.maxon` beside it, a
  type of the library tiers, as `__ManagedPages` is), whose last owner's drop unmaps the view, closes the handle and, for the
  segment that published the name, withdraws it, so a segment goes when its owner's scope ends or when a function that consumes
  it returns (see "Where it differs from Maxon" in DIFFERENCES.md). The compiler emits the drop (`libraryNativeDrops`, `rt.shm.drop`), which reads
  the box's words: the handle, the base of the view, its bytes and what withdraws the name, a zero-terminated copy of the path
  of `shm_unlink` or of the file of `/dev/shm` that the publish holds (`__Builtins.sharedMemoryHoldName`; 0 on Windows, where a
  section takes its name with its last handle and view, and for an adopter, which leaves the name to its publisher). A map that
  fails throws with the segment dropped. maxon's `SharedMemoryError.closed` is gone with the close. The rows under it are
  `__Builtins.sharedMemoryCreate`, `sharedMemoryAdopt`, `sharedMemoryMap`, `sharedMemoryReadWord`, `sharedMemoryWriteWord`,
  `sharedMemoryCopyOut`, `sharedMemoryHoldName`, `sharedMemoryWithdraw` (`SharedSegment.withdraw`: the name of a section no
  segment holds, as `shm_unlink` or the unlink of the file of `/dev/shm` removes it; nothing on Windows), and maxon's `sharedMemoryClose` and `sharedMemoryRelease`, which only a program
  of the rows calls (`runtime/sharedmemory.maxon`: a Win32 section object on Windows, `shm_open` on macOS and the file of
  `/dev/shm` on Linux), and the interpreter stops at each of them.
- **`FilePath`** is a record holding the path's `String` (`path`), which every `File` and `Directory` function takes. It
  is made with `FilePath.from`, or from a string literal with `FilePath from "text"`, which panics where `from` would throw.
  It is the library's type (`stdlib/system/filepath/FilePath.maxon`, which has graduated and is edited by hand), with the
  rest of maxon's `FilePath` (`join`, `parent`, `filename`, `fileExtension`, `stem`, `normalize`, `resolve`, `relativeTo`,
  `isInside`, `startsWith`, `equals`, `hash`...), `resolvedPhysically` among them, over the library's
  `__ManagedDirectory.resolve`, and `FilePathArray` is its `Array with FilePath`. `from` goes over the raw row
  `__Builtins.pathFrom`; a path the system gives (`Directory.currentPath`, `list` and `temporary`,
  `Process.executablePath`) is taken as it is through the library's own `FilePath.spelledAs`. No row of the compiler names
  `FilePath`: the OS rows take and give a path's text as a `String`. It has no `toString` and is not `Stringable`, where
  maxon's is: its text is `path`.
- **`Process`** is a built-in record with the rows above, and the library's `stdlib/system/process` (`Process.maxon`, graduated) extends
  it with maxon's `currentEnvironmentEntries()` (`StringArray`, one `NAME=VALUE` entry per element in the order the system
  reports them, `environmentUnreadable` where it hands over none), `envEntryName(entry)`, `envEntryValue(entry)` (an entry
  divides at its first `=` after byte 0, as a Windows entry `=C:=C:\dir` is named `=C:`), `envNameKey(name)` (lowercased on
  Windows, as given elsewhere), and `EnvNameValueSeparator`, and with `setPriority` and `priority` (above), `ProcessPriority`, `ProcessPriorityError` and `PriorityReading`, and with `namespace`, `endDescendants` and `hostname` (above), `HostnameError`, `DescendantProcess` and `DescendantProcessArray`, and with `CpuTime`, `ProcessUse` and `ByteCount` (what a child used, see "Where it differs from Maxon" in DIFFERENCES.md) and `list`, `entry`, `ProcessEntry`, `ProcessEntryArray` and `ProcessError` (the processes of the host, see "The OS"), and `open`, `ProcessHandle`, `ProcessDetails`, `ProcessOwner` and `UserId` (an open process, see "The OS"), and `Signal`, `SignalNumber`, `TreeEnd` and `OsErrorCode` (`kill`, `signal` and `killTree`, see "The OS"; `TreeEnd` is also what `StreamingSubprocess.endTree` gives), and `InterruptWatch`, `InterruptError`, `Signals` and `InterruptAlarm` (a watch of signals, see "The OS"). The entries are `__Builtins.osEnvironmentEntries()`
  (`rt.os.environmentEntries`, `runtime/environment.maxon`), the whole environment of one moment in one call, which throws
  `environmentUnreadable` where the system hands over none: the block of one `GetEnvironmentStringsW` on Windows, converted
  from UTF-16 entry by entry, and on Linux, macOS and wasm32-wasi a copy of the process's store, taken under its lock.
  maxon's `environmentVariable`, `executablePath` and `id` stay the built-ins' own, which read the
  system directly where maxon's `environmentVariable` walks the entries. A `__ManagedMemory` of bytes has maxon's `byteAt`, which is its `get`.
- **Errors** are maxon's enums, cases and all, but for `FileAccessError` and the two of a delete (docs/DIFFERENCES.md): `FileAccessError`
  (`notFound`, `accessDenied`, `busy`, `failed`), `FileDeleteError` (`notFound`, `accessDenied`, `busy`, `isLink`, `isDirectory`,
  `failed`), `FileWriteError` (`failed`, `notFound`, `accessDenied`, `alreadyExists`, `busy`, `partialFileLeft`),
  `FileHardLinkError` (`notFound`, `accessDenied`, `alreadyExists`, `isDirectory`, `otherVolume`, `unsupported`, `notPermitted`, `failed`),
  `FilePermission` (`normal`, 0666, the default of `mode:`, and `executable`, 0755, subject to the umask on Linux and macOS),
  `FileRenameError` (`failed`, `notFound`, `accessDenied`, `busy`, `alreadyExists`), `DirectoryListError` (`notFound`,
  `accessDenied`, `listFailed`), `DirectoryDeleteError` (`notFound`, `notEmpty`, `deleteFailed`, `busy`, `isLink`,
  `notADirectory`),
  `ProcessIntrospectionError` (`pathUnavailable`, `variableUnset`, `environmentUnreadable`), `FilePathError`
  (`invalidCharacter`, `notFileURL`, `malformedURL`, `noParent`) and `SubprocessError` (`executableNotFound`,
  `spawnFailed`, `busy`, `ioFailed`, `timeout`, `treeNotEnded`, `detachRefused`, `inputTooLarge`, `statusLost`, `outputHeld`,
  `foundRelativeToWorkingDirectory`). Which
  case a failure is comes from the Win32 error, as maxon's runtime tells them: not found (2, 3), access denied (5),
  busy (32), already exists (80, and 145 for a directory that is not empty), and the operation's catch-all for any other. Cases that nothing here fails with are
  kept so that a `match` is the one maxon needs. The file errors, including `FileReplaceError`, have `failure()`, which answers a `FileFailure` (`notFound`, `accessDenied`, `alreadyExists`, `busy`, `failed`; `partialFileLeft` and `publishedUnsynced` give `failed`) whichever operation failed: the library's `stdlib/system/file`, converted from maxon's `File.maxon`, extends the built-in enums, as `stdlib/system/directory` extends `Directory`, and declares `FileFailure`; `FileSize` and `Timestamp` are built in, since `FileInfo`'s fields have them (`Timestamp`'s conformances, order and decimal text form are `stdlib/core/Timestamp.maxon`, and its constructors and conversions to and from RFC 3339 text and the clocks' counts `stdlib/system/clock`).
- **`Subprocess.run`** takes an `Executable`, the library's union (`stdlib/system/subprocess`), as maxon's is: `Executable.name(n)`,
  searched for as the library's `Subprocess` searches it, or `Executable.path(p)`, whose text (`displayName()`, with `./`
  before one that has no directory part) is what the row is given. Each argument is quoted as the C runtime's
  `CommandLineToArgvW` splits it back: one that is empty or has a space, a tab or a quote is quoted, as maxon's runtime
  decides it, and a quote is escaped with a backslash after doubling the backslashes before it (`runtime/commandline.maxon`). The run
  collects the whole of standard output and standard error through separate pipes, draining both concurrently. Its standard input is
  the program's. A name that is not found is `executableNotFound`, and one found only through the working directory is
  `foundRelativeToWorkingDirectory`.
- **`MxSubprocess.run` and `Configuration.run`** collect up to 16 MiB per stream by default. A configuration can
  set `OutputDestination.collect(limitBytes)` for either stream, where zero allows no byte. A byte past the limit
  ends a running child and its tree as a deadline would and throws `MxSubprocessError.outputTooLong` even if the
  child has already exited. The error names the stream and limit and holds both prefixes, each cut at its limit.
  If the tree's end fails, the error is `treeNotEnded` with `TreeEndCause.outputTooLong`.
- **`Debuggee.launch`** starts a program as the caller's debuggee (maxon's built-in `Debuggee` record, which the library
  extends), on Windows only: on another system it panics. The library's `DebugPort` (`stdlib/system/debuggee`) then drives
  it through the Win32 debug API, as the compiler's debugger does. Only the thread that launched the debuggee may wait for
  its events, so the caller pins its green thread first (`Scheduler.pinToMachine()`). The runtime's entry is
  `runtime/debuggee.maxon`; the interpreter drives no debuggee, so a program that does is `// native-only: debugger`.
  `tests/run/debuggee-drives-a-child-through-the-debug-port.maxon` starts a child as its debuggee, reads its image and
  registers, plants and lifts a breakpoint at its entry and lets it run to its exit.
- **`Subprocess.run`'s `deadline:` is required**, a `WaitDeadlineMs` and never `none`, where maxon's is an optional `WaitDeadline`, since every run that collects a child's output has a
  bound (a built-in's only default argument is the case of an enum, `mode:` of the writes). A child meant to live long is a
  `StreamingSubprocess` or a `runDetached`. When the deadline passes the run ends the child and the tree it started, as maxon's
  does, and throws `timeout`; the output the child had written is lost with it.
- **A cancel of the coroutine that a run waits in** (`p.cancel()`, or the drop of its promise) ends the wait and no process, where
  maxon's leaves the wait to the child's exit and Go's `exec.CommandContext` kills the child: the run closes its ends of the child's
  pipes, drops the output it had read and throws `ioFailed` (`MxSubprocessError.ioFailed` with a reason that says so, and the built-in
  `SubprocessError.ioFailed`), `__Builtins.runProcess` throws `RunProcessError.statusLost`, and the child is left running, with
  `endsTreeAtExit` too, and is reaped once it exits. During collection the first to claim the running child's end
  decides the outcome, whether a collection limit, the deadline, a cancel or a `RunEnd`. The wait does
  not end while an end of the tree is in progress. A run made by a coroutine that is cancelled already
  starts its child, where Go's `Start` under a context that is done starts none, and then ends its wait so, unless it finds the child
  exited and its output ended. A cancelled run's deadline and its `RunEnd` no longer reach the child, so a program that must not leave
  it ends it by the `RunEnd` before the cancel or in place of it; a `RunEnd` that is behind refuses the message of a task's cancelled
  coroutine (`SendError.cancelled`), which ends no child. An abandoned child is still of the program's tree: it ends with the program where an attached child does, and
  `Process.endDescendants()` ends it. `runChildFedAfterLine` and `StreamingSubprocess.wait` answer a cancel the same: a cancel ends
  waits, never a process, and a kill on a cancel is the caller's `RunEnd`. A fed run that reads its child's output asks after each read
  whether its coroutine is cancelled (`__Builtins.coroutineCancelled`), since the reads of a child that writes on never wait.
- **Natively**, the entries are Maxon source in `runtime/` (`os.maxon`, `subprocess.maxon` and `spawn.maxon`), which calls the `W` Win32
  functions, converting the program's UTF-8 to UTF-16 and back (`text.maxon`; a byte that is not UTF-8 and a lone surrogate
  become U+FFFD), and splits the command line by the C runtime's rules (`commandline.maxon`): 2n backslashes before a quote
  are n, 2n+1 are n and a literal quote, a doubled quote inside quotes is a literal one, and the program's own name is split by
  the same rules. A command line of no character, which only a process started through the system's native calls has, is read
  as the program's path alone. The interpreter runs the entries through the same OS functions of the compiler's own runtime
  (`maxon-bin/dev/interp/os.maxon`).

### Immutable values

How data crosses [between threads](regions.md#between-threads). A value reaches another thread
as the argument of a message or its reply (see "Services"), as what the iterations of a `parallel` read (see "The
parallel loop"), or frozen: an immutable value that any number of threads hold at once. A program keeps state that
threads share in a service and sends it messages: states that share an invariant are one service, whose messages change
them together. Services run on the runtime's engine of Verona's behaviour-oriented concurrency, one service to a
message (see "Frozen values and the engine under services in the IR" in COMPILER.md), which a program does not name.

| Written | Means |
|---|---|
| `freeze(x)` | takes `x` (`consumes`) and gives a `frozen with T`, an immutable value; `T` is not a plain value (`E3910`) and must be `Droppable`, because the last owner drops it (`E3017`), and what it holds crosses between threads (`ast.unsendable`, `E3171`), since every thread that holds the frozen value reads it: a function value crosses, so a record that holds one is frozen without `E3171`; in generic code each instance is judged at its own type arguments (`ir.requireShareable`) |
| `share(f)` | another owner of the frozen value that `f` (a `let` borrow) names; the count goes up by 1 |
| `thaw(f)` | an owned, mutable deep copy of what a frozen value holds, so `T` must be `Copyable` (`E3017`) |

-  **Frozen values.** The contents are lent and never given: reading a field, calling a method whose receiver is `let`,
  reading an element, matching, interpolating, and passing the frozen value to a `let` parameter of the type it holds all see
  the contents (`d.title`, `d.total()`, `describe(d)`). Anything else is refused: assigning through it, a `mutates`
  argument, a method that takes `mutates self` or `consumes self`, or a `consumes` parameter is `E3197` (whose `fix`
  for a `consumes` parameter passes `thaw(...)`, when the contents can be copied), and taking a
  part out of it is `E3901`. An element of a frozen collection is part of its contents however it is reached: a `for
  mutates` over the collection is `E3197` at the collection, a `for` that would call a `createIterator()` on a frozen
  value, or the `current()` or `advance()` of one that is its own cursor, is `E3197` where that method takes its receiver
  as anything but `let`, and a change through the variable of any loop over it, or
  through what a method lends from it, is `E3197` where it changes it. So is a change of frozen contents selected from,
  or lent out of, a place that a call lends, and a `mutates self` method returns none of them (`E3926`). A `mutates` match binding over the contents is
  `E3197`. The type system tells a frozen value from its contents by the type `frozen with T`: a value
  where `frozen with T` is wanted, or the reverse, is `E3005`, whose `fix` writes `freeze(...)`, or `thaw(...)` when the
  contents can be copied. A
  place's path gains a step into the contents (`maxon-bin/check/paths.maxon`), and every rule about places, borrows and exclusivity applies
  to it as it does to a field.
  A frozen value keeps the conformances of the type it holds, as maxon's `immutable` data keeps its type: passed to a
  `let` parameter of an interface that `T` implements, it is lent its contents in a box of the caller's frame with `T`'s
  table (a `mutates` parameter is `E3197`); put in an interface value that owns it (a binding, a field, an element, a
  `consumes` parameter or a `return` of the interface), the box holds the frozen value itself, one owner of it, with a
  table of `frozen with T` whose drop and copy entries are the frozen value's and whose methods are `T`'s, each called
  with the contents (see "Interface values in the IR" in COMPILER.md), so this is allowed only where every requirement of the
  interface, its inherited ones too, reads its receiver: one that takes `mutates self` or `consumes self` would run on
  contents that are immutable and shared, and is `E3197` at the box, naming the requirement (maxon refuses the write
  at the call instead, `E3207`, since its interface value keeps the capability of what it holds; see "Where it differs
  from Maxon"). A frozen `String` is not held so (`E2015`: its table would read two words out of the frozen value). A
  cast takes the frozen value back out (`try s as frozen with T`). As a type argument, `frozen with T` meets a bound that `T` meets, by `T`'s conformance, where a call
  through the bound runs `T`'s method on the contents, so a `Map` takes frozen keys (`[freeze(b"ab".clone()): 1]`). A
  generic body is checked once, so that bound is met only where every requirement of the interface reads its receiver
  (`let self`), is not static, gives no `Self` and takes `Self` only as a `let` parameter, whose contents the method is
  lent: a bound with a `mutates self` requirement is `E3017` for a frozen value, where maxon refuses the write in the
  body (`E3207`). A method that an extension of an interface adds is no requirement, so no bound judges it: called through a
  bound on a frozen value it runs on the contents, and each instance holds it to what a bound holds a requirement to: it
  reads its receiver, gives no `Self`, and takes `Self` only as a `let` parameter, whose contents it is lent (`E3017` at
  the call). A frozen interface value meets a bound of its own interface,
  whose calls go through the table of the box it holds; a `let` parameter of that interface is lent that box, and it goes
  into no other interface value (`E3005`). `clone()` of a frozen value, and of anything that holds one, is a
  `share`: the copy is another owner of the same value, never a new value; `thaw` is how to get a mutable copy of the
  contents. There is **one count per frozen value**, however many objects it holds. A frozen value is built from a value
  that was owned (a tree) and given up by `freeze`, so what it holds is either part of that tree or a counted value that
  existed before it, and nothing can be added to it afterwards: counts form a DAG and no cycle of frozen values can
  exist. A string literal and a constant are immortal and uncounted.

### Coroutines: async and await

maxon's surface, on the green threads of the runtime (see "Green threads" in COMPILER.md):

- `async f(args)` starts a call as a **coroutine** of the caller's strand and
  gives its **promise**: `Promise with T` of a function that returns `T` and throws nothing, `Promise with (T, E)` of one
  that throws `E`. The caller goes on; the coroutine runs once the caller waits, and the strand's members never run at once.
  `await p` gives what the function returned, and stands alone as a statement where it returns nothing; a promise whose
  function throws is awaited with `try await p otherwise ...` (every form a call's `try` takes), and a plain `await` of it
  is `E3057`. `sleep(milliseconds)` (a `Milliseconds`) parks the green thread, maxon's library function (`stdlib/system/sleep`,
  converted, over `__Builtins.sleep`, with `ForeverMs`), and `Scheduler.yield()` lets the members of
  its strand that wait run first, else the runnable green threads. `File.exists(path)` is maxon's, as I/O.
- **`async` starts any call that the call without it is**: of a function or a static function, of a method of a value, an interface
  value or a value of a bounded type parameter, of a closure or another function value, and of a built-in, one of the raw surface
  (`__Builtins.*`) among them. What the call is made on, the receiver or the function value, follows the rules of an argument: a
  method's `self` is taken as it declares, and a function value is read, or changed where its type `mutates captures`. Where the
  call only borrows it, it is lent until the await, or belongs to the coroutine where the statement makes it.
- **An await fails where its call can.** Where the range analysis proves the one failure of a built-in access (an index inside the
  collection, a collection that is not empty), the call without `async` needs no `try`, and neither does the await of the promise it
  started, directly or through the `let` that holds it (`check.startedAccess`, `ast.Typing.sureAwaits`): the index is copied at the
  start and the collection is lent until the await, so what was proven still holds when the coroutine reads it. A `try` there
  handles nothing and is refused as the call's is (`E3944`).
- **`await async f(x)` is known as `f(x)` is.** What the range analysis knows of the call's value, a count compared, the key that a
  table's push gives, a new collection, and what it knows of what the call changed, it knows of the await that takes the call at
  once (`ast.madeCall`). Of the value of a kept promise it knows what its type says. What the place of the result needs, the
  element type of an `Array.create(0)`, reaches the call through the await, and through a promise that is needed.
- **A start body** (`maxon-bin/ir/startbody.maxon`) is what the coroutine runs where no function's code alone makes the call: for a
  call with a receiver, of a function value or of a built-in, for a function that is copied into its calls (a lazy or a vector
  parameter), for a byte that a method lends, for a frozen temporary at a `let` parameter that reads what it holds, for an
  argument that an interface value only borrows, and for an argument that lies in a temporary or borrows one. It is a body of the function
  around it (`main$start0`), as a closure's is, and holds the call lowered as the call without `async` is. What the call is given is
  computed at the start and is the body's parameters: the receiver or the function value, each argument and each default. What the
  coroutine owns and the call only borrows is a local of the body's, dropped when the call has returned or failed; the temporaries
  that an argument lies in or borrows are such locals too, a parameter each, and end last. A conversion whose words lie in the frame
  of the code that makes it is the body's to make, never the caller's, which the promise may outlive: the
  interface value that a `let` parameter borrows an argument in, whichever expression of the argument makes it (each side of a `try`
  whose values join at nothing but the interface boxes its own), crosses as the words of its box, with a copy of those of a value held
  in place, and the body makes a box of them (`ir.CrossingBoxes`), but where the
  await takes a place that the call lends, which may lie in the box and whose promise never leaves the caller's frame; and
  an array that moves in crosses whole, of which the body makes the view. The coroutine
  of any other call runs the function itself, through a thunk that every start of the function shares.
- Refused (`E2015`): `async` of what is not a call; of a case of a union, which calls no function (its value needs no `async`), nor does a view of boxes as addresses
  (`__Builtins.boxesAsAddresses`); of a
  message to a service, whose send already gives a promise of the reply; and of a call that gives a `consumes` parameter or
  a `consumes self` a value that is not
  `Droppable`, which a cancel before the start would have to drop, unless it is a temporary written with nothing to end or its own statement awaits the call (`await async conn.close()`), since a
  coroutine that is still awaited starts whoever cancels the awaiter (`check.requireStartDroppable`): a promise is held to what it gives, and the owner of a
  service is refused. A function that gives a vector is `E3986`. An async call passes any number of
  arguments: a coroutine holds eight argument words, a String passed by value taking two and every other argument one,
  what the call is made on, the count a FixedArray static takes and the area of a result held in place or of a lent tuple one each
  (`ast.coroutineParts`, of the
  instance the call starts), and a call that passes more puts every word in an argument image that the coroutine's
  thunk frees once it has read them, whether the function runs or the coroutine is cancelled before it starts.
  A float argument is written into the coroutine as its bits, and the coroutine's thunk passes it in the xmm register the
  function takes it in; a float result comes back as its bits, the same way.
  `await` of what is not a promise is `E3005`. An async call may start any function, one that never waits too (see
  "Where it differs from Maxon").
- **What the coroutine takes of its caller** (`maxon-bin/check/ownership_async.maxon`), where maxon shares by counts. The rules
  below hold for a promise that a later statement awaits. In a statement that awaits or cancels the coroutine it starts (`await async
  f(...)`, `(async f(...)).cancel()`) nothing of the caller runs before the coroutine ends, so the call is held to the rules of the
  call without `async` and to no other: what the statement makes stays the statement's, which drops it at its end, also after an
  error that a `try` of the statement takes, an argument may lie in such a value or borrow it, and a `mutates` parameter takes any
  place that it takes without `async`. `f(self)` in a `mutates self` method is no such place: a `mutates` parameter may
  replace its argument whole, and `self` is refused there with or without `async` (`E2013`). An `await` of a conditional or of a
  match is the conditional or the match of the awaits, through any nesting and parentheses (`await (async a(x) if c else async
  b(y))` is `(await async a(x)) if c else (await async b(y))`), so each branch's call is awaited where it starts; a branch that
  panics stays as it is, and a `try` around the `await` covers the conditional. `(X if c else Y).cancel()`, where every value of
  the conditional or the match is written `async ...`, is likewise the conditional of the cancels. The check writes the tree so
  (`check.distributes`), and every later pass meets what it meets where a program writes that. The rules of the others:
  - a scalar is copied, and a value passed to a `consumes` parameter moves in;
  - a place passed to a `let` parameter, a field, an element or what a method lends among them, is lent to be read until the
    promise is awaited: the caller may read it, but changing it, moving it or passing it `mutates` is `E3943`. What an
    element or a lend lies in is what is lent: the collection, the receiver, every argument the call may lend it from and
    the local that holds a `try`'s fallback, where the fallback stays in its block (below). A promise is such a place: a parameter that only reads it is lent it, and an await, a
    cancel or a move of it before the coroutine's own promise is awaited is `E3943`;
  - what the statement makes and drops cannot be lent, so where an argument lies in such a value (`rows().get(0)`, `makeBox().name`,
    `makeBox().label()`) or borrows it (`makeBytes().slice(0, endIndex: 4)`), the temporaries that the argument's own expression
    makes move into the coroutine with it (`ast.Typing.asyncHeld`), which drops them once the call has returned or failed, or at a cancel
    before the start. The words of a value held in place, a view's among them, move in as a copy, so such an argument ties the
    promise to nothing. A tuple or an interface value that a call lends (`larger(a, b: b)`) has its words in the frame
    (`ast.takesResultArea`) unless the function lends it by address (`ast.lendsByAddress`), so its promise is tied (`E3212`), and in generic
    code a promise that leaves the function is `E3212` at each instance where what the call lends has such words
    (`ir.requireInstanceStays`). What the compiler cannot follow, as what the result of a promise from elsewhere borrows, is `E3927`.
    A temporary that is bound to its green thread or can hold a `Reply` does not leave, so the call is refused
    (`check.requireHeldLeave`) as one that is given such a value is (below). What a lazy parameter gave is no such temporary: it stays with the block (see "Lazy parameters");
  - a fallback that a `try` makes in the argument (`(try rows().get(i) otherwise Row.make(5)).label`) is such a value: where
    the argument lies in it or borrows it, it moves into the coroutine (`ast.fallbackLeaves`). The local of an earlier
    statement's fallback is lent as any local is. A fallback stays in its block, and ties the promise, where the outcome of the
    call may lie in it (`check.outcomeRoots`), its result as the place that it lends, or the result or the error as what it
    borrows, directly or through whatever of the argument only borrows, as an iterator, a view or a record of one does; where an
    arm, the right side of an `and` or `or`, or a closure of the argument stands between the argument and the `try`; and where the
    fallback may not leave its green thread;
  - a temporary passed to a `let` parameter, and a managed default the statement fills in for one, but for one that lends what nothing
    can copy, which it reads where it lies, belong to the coroutine, which drops them once the function has returned and, for a coroutine cancelled before it started, at the
    cancel; the value must be `Droppable`, as a `consumes` argument's must (`E2015`). What the place that a function returns
    `borrowed` may lie in, and what a result that holds a borrow may borrow, stays the statement's
    (`ast.Typing.asyncOwned` leaves it out), so a promise bound over it is `E3927` (below). A temporary that only borrows, an iterator or a
    record or tuple that holds nothing but one, is not where the place lies (`check.lendersKept`): it moves in, and the promise is held to
    what it borrows, as in `let p = async nameOf(try names.createIterator() otherwise return)`. A temporary that the call would change is `E2013`, as
    without `async`, but for a new function value, whose captures it changes (`async counter(3)()`);
  - the argument of a `lazy` parameter is made by the coroutine, which copies the numbers it reads at the start and is lent the rest
    (see "Lazy parameters");
  - an argument whose type holds a borrow (a view) lends what it borrows, as a place is lent: each local it borrows is lent
    to be read until the await (`E3943`, and the promise is tied, `E3212`, as to a place), so `async File.writeBinary(path,
    content: bytes)` and `content: view` are lent the array the view reads. The place that holds the view's words, or what a
    call lends it from, is lent too. An
    array given to a `let` view parameter is lent as a whole view. A temporary array given there belongs to the
    coroutine (`content: bytes.clone()`), which drops the array after the call and at a cancel before the start;
  - a view is words in the frame that starts the coroutine, which gets a copy of those it reads out of a record, so a promise whose
    call was given one at a `let` parameter is tied also where the view borrows a constant (`E3212`). A `consumes` parameter
    takes a view in a box that the coroutine owns;
  - a place passed to a `mutates` parameter lends the coroutine the variable that it is rooted at, to change until the await: any
    use of it is `E3102`, maxon's message. That is a local `var`, a `mutates` parameter, a captured variable or `self`, of the place itself, a field or an
    element of it, or what a method lends of it to be changed; and for the variable of a `for mutates`, or a payload that a match
    lends, what lends it too. So an element's collection does not grow while the coroutine has the element's address. A
    parameter and `self` are lent as maxon lends a parameter's cell: the
    promise is tied, so it is awaited before the function returns, while the function's caller still lends it the
    place. A function value that lives on and borrows what is lent is `E3186`. Where the variable stands for a
    place that another holds (a loop's element, a payload), what the coroutine left there is stored back and read again at the await
    (`ir.keepOwed`).
- **What a coroutine may not have**, since it is a green thread of its own, is a value bound to the green thread that made it (`E3217`), or a
  cursor or a view over one, and a value that can hold a `Reply` (`E3222`): as an argument of any convention, as what the call is made
  on, as what a lazy argument reads, and as a temporary that moves in with an argument, also where the statement awaits the promise at
  once (`ast.startRefusal`). No closure captures one either (`ast.captureStays`), and no interface value holds a `Reply`
  (`ast.boxStays`). A value whose type mentions a type parameter is judged at each instance of the generic code, at the `async` call or the
  capture (`ir.requireStartCrossings`, `ir.requireCapturesStay`, `ir.requireLeaves` for a temporary), and the message names the instance
  and the use that binds the type parameter (`ir.bindingText`).
- **An await of a function that returns a managed place or a view `borrowed`** (a lent promise) is the place that the call without `async`
  is: every rule of a borrowed result asks `ast.lendingCall` for the call whose place an expression is, and for an await the
  answer is the awaited call, which the check records at the await (`ast.Typing.awaitedLends`), found through the operand or
  through what the operand's local was declared with. So the place is held to the call's lenders from the await to its last
  use (`E3186`; before the await the coroutine's lends above hold them), is moved into no owner (`E3900`, `E3901`), is returned
  only from what the caller lent (`E3926`), and may stand under a `try` with a value for a failure, in a `match`, a `for` or a
  destructuring, as the call may. Where the call lends by address (`ast.lendsByAddress`), the start body gives the promise the address and the
  await reads the place there (`ir.awaitsAddress`), so a change through the await, an assignment to an item of a tuple, a `mutates`
  argument or a method that `mutates self`, reaches the place under the rules of the call, and ends what the range analysis knew of it
  (`check.viewedValue`). A scalar place is lent so where the statement
  awaits the call at once; a kept promise of one holds its value, so it is tied to nothing for it and goes to no `mutates` parameter (`E2013`). The await finds its call only since a lent promise is always **tied** (below),
  also where its call lent nothing, and since its variable is given no other promise (`E3212`). Bound to a variable it lends from no value
  that its statement makes and drops (`E3927`); one that a `let` of the call would keep, a constant built where it is read,
  it keeps. Nobody owns what a lent promise gives: the call of the runtime's entry says so in the IR, no drop reaches
  it, and `p.cancel()` leaves it where it lies, so its type need not be `Droppable`.
- **An await of a result that holds a borrow** (a view, a record or a tuple that holds one, an iterator) gives the value to
  the awaiter, which owns it and drops it. It borrows what the result of the call without `async` would, under the same
  rules (`E3186` for a change of a lender while it is in scope, `E3927` where it would outlive one). Before the await the
  coroutine's lends above hold the lenders. Such a promise is always **tied**, also where its call lent nothing, and its
  variable is given no other promise (`E3212`). With the await directly over its `async`, a temporary argument lasts to the
  end of the statement, as in the call without `async`; a promise bound over a temporary, or an omitted managed default,
  that the result may borrow is `E3927`.
- **An await that fails with an error that holds a borrow** gives the error to its handler, or passes it on, as the failure of
  the call without `async` does: the error borrows what every lender of that call lends (`check.errorBorrows`), so a handler
  that names it holds the lenders while it runs (`E3186`), and one that would outlive a lender, named past the `try` that
  declares it, stored or passed on to the caller, is `E3927`. The promise is held as that of a result that holds a borrow is:
  always tied, its variable given no other (`E3212`), and not bound over a temporary, or an omitted managed default, that the
  error may borrow (`E3927`), also where the handler names no error. `p.cancel()` drops the error, which reads nothing of what
  it borrows. An await of a promise that no `async` call of the function made, a parameter or one taken out of a collection,
  fails with an error whose lenders are not known, so no handler names it and it is not passed on (`E3927`).
- **A promise in a local is linear.** It is never copied, and never dropped there: on every path out of its scope it is awaited, cancelled,
  returned or passed to a `consumes` parameter, else `E3213` (a failure that ends a test aside, and one in its `parallel` loop for a promise begun before the loop). Awaiting or cancelling it again is `E3142`, and awaiting
  inside a loop one started outside it `E3100` (the loop's paths meeting refuse it no second time). Where paths meet and an await, a cancel, a store or a move spent it on only some of them, it is spent for what comes after, as maxon's is: a use of it then is `E3142` after an await or a cancel and `E3102` after a store or a move, said once, and an exit of its scope that the other paths would take holding it is `E3213` (`E3212` for a tied one), reported at the exit itself, a `return` for one, and at the `let` that bound it where the path falls off the end of the function or its block ends. A promise whose call lent anything, and one of a borrowed place or of a result or an error that holds a borrow, is **tied** to what it borrows: it is bound by the declaration
  of a local, which ends inside the scope of everything it borrows, and awaited there; returning it, storing it, passing
  it on, passing its variable to a `mutates` parameter (an `exchange`'s too) or assigning it to a variable declared before it is `E3212`, and so is any drop of it unawaited (an exit, but a failure that ends a test or, for a promise begun before its `parallel` loop, an iteration of it, or an assignment over it), as maxon's. A conditional or a match of starts that is kept, `let p = async a(x) if c else async b(y)`, is no single start, so none of
  its calls may lend (`E3212`). A
  closure that captures a promise, or that moves in a value that holds one at any depth, is `E3141` (once: neither its tie nor
  its drop is refused again), naming the way to the promise (`ast.promiseCaptureRefusal`): the coroutine belongs to its strand, and
  the closure's type says nothing of what it owns. A frozen value holds none whatever its type, since `freeze` refuses one that
  does (`E3171`), and a view or a cursor owns none: it is `E3927`, as any borrow. A closure that moves in the state of a
  service, or a value that holds one, is refused by the same rule and code, since a state stays with its service ("Services"
  below); one that only borrows it, as a closure of a message that reads `self` does, is legal. A capture that borrows such a value (a `let` parameter, a `var` that a
  mutating closure changes) is legal, since `E3925` keeps the closure inside the borrow. A capture whose type mentions a type
  parameter is judged at each instance that is lowered (`ir.requireCapturesStay`), as `freeze` and a box are.
- **`p.cancel()`** consumes the promise as an await does, so it ends what a tied one borrows, and it takes nothing: the
  promise's result, but a lent one's, and its error must be `Droppable`, the bounds of its row, else it is `E3017`, and the program awaits
  the promise and ends the value instead. The drop of a promise that a value holds, an assignment over one and a
  discarded reply (`_ = try h.message()`) are held to the same rule, `E3919`, decided in one place (`partLacks`); a
  promise in a local is awaited, cancelled, stored or returned whatever it gives (`E3213`). The coroutine is marked
  (`rt.async.cancel`), so its thunk does not start a function that has not started, dropping what the function was given
  to own, and a sleep it is in or makes ends at once after a yield (`expireSleep` moves its timer to now), and so does a
  wait on the event queue it is parked in or makes, a read or a write of a pipe, a socket or a child's stream, an accept
  or a wait for a child's exit (`cancelEventWait` claims its wake, as a deadline does; the call answers as a cancelled
  transfer, and on Windows its overlapped operation is cancelled and its completion waited for first). A run that collects a
  child's output (`MxSubprocess.run`, `Subprocess.run`, `__Builtins.runProcess`) waits on green threads of its own, and the one
  that waits for the child is a cancel child of the coroutine while it waits (`attachChild`), so the cancel ends the run at once,
  or after an end of the child's tree that is in progress (`cancelEnd`, see "`Subprocess.run`" under "The OS"). A call that blocks
  its thread instead, outside the event queue (a regular file's read or write on every system, a FIFO's on macOS, as Go's
  `os.File` keeps them, and a read of standard input or a write of standard output or error, a plain call in the blocking
  bracket whatever the stream is, as Go's `os.Stdin` and `os.Stdout` make them on a stream they inherit blocking), is not interrupted: the cancel waits for it to return. A FIFO's read on macOS waits in `poll` with a
  timeout that grows from 1 ms to 50 ms (`readSlot`), not in a blocking `read`: macOS can lose the wakeup of its last
  writer's close, after which a sleeping read waits for good (Go's `os.File` has the same hazard), and gives no poll event for
  that close, so the end of the file is read when a timeout ends. An open of a FIFO that a signal breaks off
  is made again (`openPathBytes`, as Go's `os.OpenFile` on macOS, golang.org/issue/11180), so a writer that opens, writes,
  closes and exits between the signal and the retry leaves the retried open of the reader waiting for a writer that
  will not come, as Go's does. Nor does a cancel end a log call to a program's own `LogWriter`, which waits until its
  record is written ("The log library"). The cancel then waits for the coroutine
  as an await does and drops what its function gave, a value or an error. **Only the end of a promise keeps a function from
  starting**: a coroutine that a cancelled one awaits is marked too (`rt.async.requestCancel`), but it starts, has its waits
  end at once, and gives the await its own value or error. `p.isComplete()` is whether the
  coroutine or the reply has finished (`rt.async.complete`), which neither waits nor consumes the promise. `p.inner` is
  maxon's raw green-thread handle of a promise, which only the library tiers read (`E3185` elsewhere, in maxon's words,
  naming `isComplete()` and `await`): a `Count` that is never 0, one for each promise, and the same wherever the promise
  moves, its green thread's address (`rt.async.handle`, the promise's own word; the interpreter gives the promise's object).
  It reads the promise in place, so it neither waits nor consumes it. `p.requestCancel()` marks the coroutine as a cancelled one's
  await does, waits for nothing and leaves the promise to be awaited. It reads the promise as `isComplete()` does and drops
  nothing, so it has no bound, and what a tied promise was lent stays lent until the await. A second request, one to a
  finished coroutine and one to a reply, whose message runs on, change nothing. The library's dial ends its losing racer so,
  and closes the connection that the racer made all the same.
  So every coroutine ends before the frames that lent it anything do, and its borrows are those frames' own.
- **`p.wait(deadline)`** takes `mutates self` for the promise's single waiter slot. Even a tied promise may wait
  because the call cannot replace it. The promise and its loans stay with the caller until await or cancel.
  `WaitDeadline.none` waits indefinitely. `WaitDeadline.within(ms)` gives the wait one positive budget in monotonic
  milliseconds. `rt.async.waitFor` returns true for completion including failure visible at the final check, and false
  for expiry with the work still pending. Expiry leaves the work alone. Cancellation of the waiter asks a pending
  coroutine to end early once and keeps the deadline. Service replies and stop watches ignore the request.
- **In the IR** an async call is one instruction, `%p = async f(%a, %b)`, whose arguments are lowered as the call's
  would be; the backend makes the coroutine with the address of the function's thunk (`async <f>`, written in each unit
  that starts `f`, the link keeping one), writes the words into it and queues it in the strand. An await is the
  runtime's: `rt.async.await` for a function that throws nothing, and `rt.async.wait`, `rt.async.error` and
  `rt.async.take` with the failure branch of a call for one that throws. A promise's drop routine cancels it as
  `p.cancel()` does and queues it on the running green thread (`rt.async.drop`), and never waits; it meets the empty place an await
  leaves too. The code that drops a value of a type that may hold a promise (`ast.dropSettles`; a function value, an interface value, a
  frozen value and a service hold none) calls
  `rt.async.settleDrops` after the drop, which waits for each promise queued (`rt.async.dropWait`) and drops what it gave
  (COMPILER.md, "Drops of promises").
- **The interpreter** runs coroutines, sleeps and yields as the runtime does ("The interpreter", `maxon-bin/dev/interp/strands.maxon`):
  a coroutine is a thread that runs only while it holds its strand, and a sleep parks its thread on a timer of the
  interpreter's clock.
- **Promises in containers and fields.** A promise held by an array, a map, a record, a tuple or a union's payload is
  dropped with its holder, which cancels it (`partLacks`: a promise part is `Droppable` where its result and its error are, a promise of its own in a local is
  must-use); a store into a promise field drops what the field held. A type argument is judged at its parameter's
  `Droppable` bound as such a part, as maxon judges it, and the owner of a service does not meet the bound (`E3017`), so a
  `Map with (K, Promise with T)` holds promises of `Droppable` values: its
  drop and its `remove(key)` cancel what they drop, and a read of one out of it lends it, so an await of what `get(key)`
  gives is `E3141`. A promise leaves an array only by a door that removes
  it, `pop`, `remove(at)`, `swapRemove(at)` or `drain()`, or is kept in a `Slots` and taken with `take(at)`: an await of
  `ps.get(i)` or of the variable of a `for` over the array moves out of an element, which is refused (`E3901`, `E3900` for a
  borrowed array) with that advice, and no slot of an array of promises is ever empty. A
  drop cancels every promise the value holds, at any depth, before it waits for any, so none of them that has not started
  starts, and it ends once every one of their coroutines has; a promise in the result of one is cancelled once that result is
  dropped, after its coroutine ended. A value that holds a promise is not
  put in an interface value (`E3919`), which crosses with what its box holds, and does not cross (`E3171`, `E3216`,
  `E3217`).
- **`promises.awaitAny()`** on an `Array with Promise with ...` gives the `ElementIndex` of the first promise that has
  finished, and else waits, registered as the waiter of every one through one selector, as
  Go's select shares one sudog among its cases (`rt.async.awaitAny`). It consumes no promise. Each promise has room for
  one waiter, so both `Array.awaitAny` and `Slots.awaitAny` take `mutates self`. Declare the collection with `var` or
  lend it through a `mutates` parameter or receiver. The check judges the wait by the promises' origins, as for `await`.
  On an array of anything else the call is `E3004`.
- **`promises.awaitAnySuccess()`** requires `FallibleAwaitable` elements (`E3017`) and takes `mutates self` on
  both `Array` and `Slots`. It skips holes and failed promises, returning the lowest successful index found on
  a scan, or waiting while any promise can succeed. Empty and all-failed collections throw `PromiseError.noSuccess`.
  The call leaves every promise in place, with its value or error.
- **`awaitAll()` and `awaitAllSettled()`** take every promise from a writable array or `Slots` in index order,
  skipping empty slots. Both wait for every completion. The first gives results or throws the lowest indexed
  error, requiring droppable results and errors for fallible work. The second accepts only fallible work and
  preserves every outcome, including linear values. See [Collecting Every Promise](LANGUAGE_REFERENCE.md#collecting-every-promise).
- `get(i)`, `first()` and `last()` of an array of promises lend the element, as every element read does ("A read of an
  element lends it" in "Where it differs from Maxon" in DIFFERENCES.md), and a promise leaves the array only by a door that removes it ("A
  promise leaves an array only by a door that removes it"), where maxon takes it out of its slot at run time.

### The parallel loop

`parallel` is a `for` whose iterations run at once on the processors, one obvious spelling for each need: `parallel i in a
upto b 'l'`, `parallel x in xs 'l'`, `parallel (i, x) in xs.enumerated() 'l'`. Its first spelling, `parallel for`, is gone:
the `for` after the keyword is a syntax error.

A parallel loop takes one clause, `has workers n`, before its label ("Layout" says where a clause stands), which caps
how many of its chunks run at once, the caller's among them: the loop runs on at most min(n, the
runtime's processors) processors, reserving none, as Go's `errgroup.SetLimit` limits the work in flight. Its operand is a
`WorkerCount`, a count from 1, evaluated once before anything of the loop, where the loop's variable is not in scope; a
computed value is converted by its writer (`try (Scheduler.processorCount() / 2) as WorkerCount otherwise 1`), so a cap of 0
is a value its type refuses and nothing aborts at run time. A cap of 1 runs the loop as one chunk on the caller, the path a
single processor takes, with no job and no allocation; nested loops each have their own cap. A loop with no `has workers` clause runs on
every processor and calls `rt.parallelRun` as it always has; one with it calls `rt.parallelRunCapped`, which clamps the
processors before the split (`runtime/parallel.maxon`), and the interpreter's seeded model takes at most the cap of workers. A second
`has` clause and a `has` clause on a plain `for` are syntax errors (`E2010`), and another word after `has` is `E2001`.

The loop's spellings, one for each need:

- `parallel i in a upto b` (or `to`) runs the body for each integer of the range;
- `parallel x in xs` over an `Array` lends each iteration its own element, `x`, to change: parts of it as a plain
  `for` lets them change, and, where the function may change `xs` (a `var` or a `mutates` parameter or receiver),
  the whole element too (`x = f(x)`, or `f(x)` to a `mutates` parameter, which is given the element itself and after which `x` reads what it left), which stores into the array;
- `parallel (i, x) in xs.enumerated()` adds the index of each element. Results are written into a preallocated
  array's own elements (`var out = Nums.filled(n, value: 0)` and `parallel (i, r) in out.enumerated()`), since
  Maxon has no loop that gives values to collect.

What the body may do is proved by the checker from the borrow rules, with no run-time check:

- It reads what is around it and changes or moves only its own element and what it declares (`E3962`, which says to
  write each iteration's result into its element): an assignment, a `mutates` or `consumes` argument, a
  `mutates self` call, an await of a promise from around it.
- Where it changes a part of its element, it reads nothing from around the loop that overlaps that part, in any element of the
  array (`E3962`, `check.requireIterationsApart`): another iteration is changing it. The rule goes by place, so it is the same for the
  variable, a bare field, `self`, the record that holds the array, the array that a `for mutates` around the loop walks, what a
  closure around the loop captured, and what a function value borrows. A call of a method of the same module that only reads its
  `self` reads the parts of it that the method's body names, its closures' bodies among it, and those that the methods it calls on `self` there do
  (`check.addMethodReads`). A body that starts a coroutine which calls or is given a function value, and which its statement does not
  end by an await or a cancel at once, is taken to read all of what its closures call a method on (`check.keepsFunctionStarted`). Any
  other call reads the whole of what it is given. An element is changed only through the loop's
  variable: one reached through the array by name is another iteration's (`check.parallelAllows`).
- Each change of the element is a change of the array to all that held it when the loop began, as the loop of a `for mutates` is where it
  begins: a view, a record or a tuple that holds one, and a loop around this one that walks the array (`E3186`). A value that holds
  a borrow holds the whole variable, `t` for a view of `t.notes`, until its scope ends: a view that the body is to use beside a change of `t.names` is made from
  a copy, `let copy = t.notes.clone()`, which the refusal names. A loop that changes no element holds the array
  to be read.
- What it reads from around it is read from several threads at once, so it is what crosses (`ast.parallelRefusal`: as
  `ast.unsendable`, borrows allowed, since the loop ends before what they borrow from does): no promise and no OS handle
  (`E3963`: a pin, a trace, an open file); an interface value is read freely, since what its box holds crossed when it was put there.
  The elements of an array it walks are read on those threads too, so an array of what does not cross is `E3963` at the loop.
  A bare field of the receiver is judged by the field's type, `self` by the receiver's.
- The error of a failure that leaves the body is given to the code around the loop where it is taken, by a handler that names it or
  by the function's caller (`ast.loopFailureOf`, which the lowering asks too). It is then what a message may carry
  or a borrow, whose end `E3927` judges, and one whose type may hold a promise, an OS handle or the owner of a service is `E3963` at the failure: the coroutine of a promise that
  the iteration started runs in the strand of the iteration's green thread, which has ended by then. The type decides, whatever
  case is thrown. The loop hands on the error of one iteration and drops those of the others, so the error is `Droppable` too,
  else `E3919` at the loop (`check.requireLoopError`): the body ends such an error with a handler of its own, or throws one that
  can be dropped. An error over a type parameter with no `Droppable` bound is refused so where the loop is written, as a `try`
  whose handler names no error refuses it. Under such a `try` block, and in a `test`, the iteration drops the error, on the green
  thread that made it, and waits there for the promises it held, so it may hold one; an error that cannot be dropped, as one
  that holds a pin or a lock, is `E3919` there, at the `try` or, in a `test`, at the loop. A promise, an OS handle and the
  owner of a service are judged for crossing at each instance where the type mentions a type parameter (`ast.parallelRefusal`,
  `ir.requireParallelCrossings`).
- `continue` of the loop ends one iteration; `break` of it, a jump to a loop around it, and `return` are `E3961`,
  which says to throw an error to stop the loop or to record what was found in the element. A `break` or `continue`
  of a loop inside the body is a plain one.
- A body that throws makes the loop throw the error of the lowest index that failed. Every iteration below that index
  runs, and one past it may run too: a chunk (see "Lowering" below) ends at its first iteration that throws, a chunk
  that has begun otherwise runs to its end, and a chunk that has not begun and starts past a failed index is not run. A
  loop of one chunk (1 index, one processor, or `has workers 1`) runs no iteration past the failed one.
- It walks a range of integers or an `Array` (`E3960` for a String's clusters, a range of characters, `drain()` and
  a type with the iteration protocol).
- It may await, sleep, send to a service and nest another parallel loop; a parallel loop in a service's handler waits only
  for its own iterations, and a body that awaits a reply makes the handler `E3221` as any wait in it does.
- A cancel of the coroutine that runs the loop reaches every iteration, on whichever processor it runs, and the iterations of a
  loop that one of them runs: every cancellation point of the coroutine's own code (see `p.cancel()`) ends as it does there. A
  sleep or a wait on the event queue that one is in or makes ends at once, an `await`, `p.wait` or `awaitAny` in one asks what it waits on
  to end early, a send that would park for backpressure (in a task's loop) fails with `SendError.cancelled`, and
  `Scheduler.quiesce()` returns at once with the count as it stands. The cancel skips no iteration, and the loop returns, or throws what an iteration throws, as any
  loop does; the loop's wait for its iterations is no wait that a cancel ends.
- The reports of `Expect` that its iterations make are written as the plain `for` writes them: in index order, up to those of
  the lowest index that failed, whether the failure is caught or leaves the iteration, and also from a function that it calls, a
  loop in it or a coroutine that it starts. Each is written as soon as every chunk before its own has ended without failing, so an
  iteration that hangs holds back only the reports of chunks after its own; a panic ends the process with those unwritten. What
  `print` and `printError` write comes at once, as does the report of a service's message.

**Lowering** (`maxon-bin/ir/parallel.maxon`). The body becomes a chunk, a body of the function that the runtime's fork-join
(`rt.parallelRun`, see "The runtime" in COMPILER.md) calls with a part naming its indices, `[low, high)`, and runs those iterations in
order. The chunk has the function's slots as they are at the loop, so the body is lowered as it would be in place; the
slots and parameters it reads and never stores are copied into an environment, a frame area of the caller, and from
there into the chunk's slots as it starts, each a borrow, since the checker holds the body to reading them. The walked
array is such a slot, from which each element is lent to its iteration. A failure in the body ends the chunk with one
word and stores its index in the part; the runtime keeps the lowest index's word, which the loop then fails with where it
stands. What the word is depends on who takes the loop's error (`ast.LoopFailure`), since a body may fail with several error
types and the runtime drops every word but the lowest index's by one routine. Where a handler that names the error, or the
function's caller, takes it, the body fails with one type (`E3991`, `E3059`): the word is the error's, and a second body of the
function drops the others. Under a `try` block whose handler names no error, each error is dropped in the iteration that fails,
as its own type, and the word says only that it failed. In a `test`, the word is the number of a report, one for each case
of each operation that fails, and the test writes the report of the lowest index. A loop in the body of another takes what
that one does. A loop of 0 or 1 indices, one run off a
green thread or with one processor (`MAXON_MAX_PROCS=1`) makes no job and allocates nothing: it is one call of the
chunk, in a part area of the caller's frame. A function with no parallel loop is lowered as before, to the same IR. A helper's
green thread is the caller's cancel child while it takes chunks (`attachChild` and `detachChild` in `runtime/strand.maxon`, Go's
`propagateCancel` and `removeChild`), so a cancel of the caller marks it and ends its waits (`cancelChildren`), and one that joins
a loop whose caller is cancelled already is marked as it joins. A helper works for the service that the loop's caller works
for, where it works for one ("Which service code works for", under "Services").

Under the interpreter the loop is a seeded model of the runtime's: `rt.parallelRun` cuts the indices into 1 to 8 chunks
and makes 1 to 4 workers, each a thread that takes the next chunk in index order and runs it, which the scheduler
interleaves as any threads, so iterations of different chunks run in an order the seed decides and a body whose result
depended on the order would print another result under some seed. A worker belongs to the caller for the race rule,
for the state its message holds and for a cancel, which marks every worker that has not finished, and every worker of a
caller cancelled already as it is made. The lowest index's error wins and a chunk taken past it is not run, as natively.

### Services

maxon's surface, on the records of the service table, behaviours and green threads (`maxon-bin/check/services.maxon`, `maxon-bin/ir/services.maxon`,
`runtime/service.maxon`):

- `service Name ... end 'Name'` declares a service: it has the body of a `type` (its fields, `static function`s and methods;
  `service Ledger is noncopyable`, `service Conn implements Ends` and `export service` are written as for a type), then
  its stop policy, which says how it ends (`service Ledger has stopPolicy Drain`, "How a service ends" below), and its export
  instance methods are **messages by declaration**, so `self.handle` and `reply.later()` are written in them
  whether or not any module spawns it, and the rules of a service are checked once, at its declaration, in the module that
  declares it (`maxon-bin/check/services.maxon`, `checkServiceDecl`): its state holds no promise (`E3216`), may hold any handle,
  its own among them, and implements `Ends` where it holds a value that cannot be dropped (`E3956`, with the fix at the
  declaration); it declares no method named `stop`, the end of its owner, and no message named
  `requestStop`, `stopped`, `notifyStopped`, `post`, `mostQueued` or `isStopRequested`, a built-in method of every handle (`E3973`, at the
  method, which the built-in one would hide; a method that is no message may have the last six names); each message takes and gives only what crosses (`E3217`, `E3140`) at the message; a message or a factory takes a value
  that cannot be dropped only as `consumes` (`E3966`), a message that does names no policy but `Keep` (`E3967`), and where
  the stop policy may drop a message it has an unrun body (`E3958`, "The unrun body" below; "A linear kind" says when a generic service's are
  judged at its spawns); no message or factory may wait
  on another party (`E3221`, "Coroutines: async and await"), unless the module's check refused what crosses into it (`E3217`),
  whose wait follows from that refusal; and the policies of its messages (`E3946` to `E3951`, `E3957`, see "Backlog
  policies") are read from the declaration whoever spawns it. The messages, factories and `finish` of a service are those of
  its declaration alone: an extension of the service adds none of them, and does not give it `Ends` (`E3994`, "Extensions"). A `spawn` of a `service` of another module checks nothing of it
  again: it only holds the factory it calls to what crosses (`E3217`, `E3140`). **A generic service** (`service Box uses T`)
  is one service per instance, as any generic type's code is one function per instance: its handle is the handle of the
  instance (`Box.handle with Small`, written through a typealias as any instance is), and each instance has its own send of
  each message, its own body of each message on the service and its own finish, found and made where a module needs them as
  every instance is. A message of it whose arguments cannot be dropped at some instance gives them back from a failed send as
  a linear kind does ("A linear kind" below): where a parameter names a type parameter, the union is over the service's type
  parameters and the message's entry holds it at them, which a send substitutes at the instance of the handle it goes through,
  and a message whose reply may fail at its await with more than its handler throws has the await's error any service's has.
  Every type the compiler makes for a generic service is named at an instance of the service, as the service's own name is:
  the type arguments written after the member are the service's (`Box.request with Small`, `Box.take.sendError with Small`,
  `Box.work.awaitError with Small`, `Box.Message with Small`), the member written bare outside the service is `E2056` and inside it names the member
  at the service's own parameters, and a `with` after a member of a service that is not generic is `E2055`. A sender takes a
  send error with `otherwise (e)` and ends it with `match consumes e`. The declaration is checked once with `T` opaque; what its state holds and what a message takes, replies
  or throws at a type `T` builds is judged at each spawn, at the instance it starts, and told there (`ast.instanceCrossings`,
  `ast.instanceStateRefusal`: `E3217`, `E3140`, `E3972`, `E3216`, `E3956`), at a spawn in generic code at each instance of that
  code (`ir.requireSpawnCrossing`); a message parameter that is `T` itself is refused at the spawn, as maxon's is, unless
  `T` is bounded `sendable`. What crosses at such a `T` is judged by the bound where the instance is written (`E3215`),
  and at a spawn in generic code by this rule too. The same two places hold each instance to the linear rules where the
  declaration could not (`ast.instanceLinearRefusals`: `E3966`, `E3967`, `E3958`), and a post and an `I.handle` are judged at
  the instance of their handle (`E3968`, `E3177`; "A linear kind" below).
  The spawn infers the service's type arguments from the factory's arguments. A value held at
  an interface type supplies that interface as the type argument, both directly and through a generic function.
  `E2015` refuses a factory that names one of the type's parameters in none of its parameters, a spawn whose arguments
  are the enclosing generic type's own parameters, and a service whose type bounds its parameters with a
  `where`. `service` is a reserved word (see "Where it differs from Maxon" in DIFFERENCES.md). A `type` has no messages: `self.handle`,
  `reply.later()` and `has backlogPolicy` are valid in a service alone (`E3222`, `E3946`).
- `spawn T.f(args)` starts the `service` `T`, whose static factory
  `f` returns `T`, and gives its owner, a `T.owner` (the next bullet; `E3134` for any other target, a type declared with `type` among them,
  whose fix declares it `service` where a file of the program holds the declaration, and, as maxon words it, a `T` that nothing
  declares as a type, `spawn Calc.create()` with no `Calc`, or a chain `a.b.f()` that names no type of a module and whose head `a` is a value in scope or names nothing,
  `check.requireSpawnHead`). A mailbox has no capacity. A factory
  that cannot throw runs as the service's first message; one that throws runs where the spawn is, and the spawn fails
  with its error (`try spawn ...`). A factory that throws nothing has the handle of the service its spawn starts as `self.handle` (below), and can arm what
  posts to it or send the handle on before the service's first message runs; one that throws runs before its service exists
  and has none (`E3953`).
- **A service's state** is a value of its type, and a service runs on the one that its factory returned. Only a static
  factory of the service (a static function of it that returns it) makes one, and a spawn alone calls a factory: a call of one
  through any other door, a call, an `async` start, `T from "..."`, is `E3972` (`refusesFactory` in
  `maxon-bin/check/calls.maxon`), and so is a record literal of the type anywhere but in the body of a factory that returns that very type, its type arguments included (`refusesStateLiteral` in
  `maxon-bin/check/access.maxon`): in another function, in a `static let`, in a closure of the factory, or in a factory of `Box with
  T` that returns a `Box with Number`. A state is never copied (`E3918`; its type is not `Copyable`, `E3017` where a type argument
  must be). It never crosses to another green thread: as a message's or a factory's parameter or a reply (`E3217`), a message's
  error (`E3140`), a frozen value (`E3171`), an interface value (`E3217`), an error out of a parallel iteration (`E3963`), or a
  capture that a closure owns (`E3141`). No state holds one, of its own service or of another (`E3972`, at the field, or at the
  spawn where a type argument is the state). Generic code is judged at each instance. The state is lent: a message, a `finish` and
  a factory call methods of it, pass it to `let` and `mutates` parameters, and the coroutines, the closures and the parallel
  loops of a message read it.
  A factory may make more states of its type than the one it returns, which end with it and which the code of its own service
  alone uses. So the state a message reads as `self` is the one its factory returned, and
  `self.handle` is its own service's on every state that a service's code reaches: the
  runtime takes the service whose code runs, with no check. The states that are no service's are a throwing factory's, which
  runs in the task that spawns it, before its service exists: `self.handle` panics in a method that it calls on one ("off a
  message of its service"), and in one that the task calls on a state that the factory threw to it. A message, a factory or a
  `finish` starts no such factory (`E3221`), so its states meet no other service's code.
- **The owner of a service** (`TypeKind.builtinOwner`; `callOwner` in `maxon-bin/check/services.maxon`, `ownerIntoHandle` in
  `maxon-bin/check/handles.maxon`) is what a spawn gives, `T.owner`: it sends as a handle does, and `o.handle` gives a new `T.handle`
  of its service. It is never copied: a `clone()` of it, or of a value that holds one, is `E3918`, whose fix writes `o.handle`.
  It does not cross between threads: a message's or a factory's parameter or reply, a frozen value or an interface value that
  holds one is `E3217`, `E3140`, `E3171` or `E3919`, and a closure does not capture one (`E3141`, as a promise); the body of a
  `parallel` may send through one. Where a `T.handle` or an `I.handle` is expected, an owner in a place lends a new handle
  there and stays where it is (`ast.Typing.ownerHandles`), as `T.handle` becomes `I.handle`; an owner that no place holds, a
  spawn's or a call's, would be dropped there, so it is `E3919`, whose fix binds it with `let` on the line before and passes
  `x.handle` (`register(spawn Logger.create())`). An owner has a handle's `requestStop()`, `stopped()`, `notifyStopped(m)`,
  `isStopRequested()` and `mostQueued()`. **`o.stop()` is the end of an owner** and consumes it: it gives the service the end
  its declaration says ("How a service ends" below) and, in a task, returns once the service has ended; in a service's code
  it returns at once, and that service's own end waits for the child's. A **task** is a thread that works for no service:
  `main`, a test body, their coroutines and the helpers of their `parallel` loops. After `o.stop()`, a send, `o.handle`, a
  place that takes a handle or a second `stop()` reads a moved value (`E3102`), whose message names the two programs the
  author may mean: send before the `stop()`, or ask with `o.requestStop()` and end with `o.stop()` afterwards.
  `_ = spawn W.f()` is the one-shot; `_ =` of any other value that is or holds an owner, not a place, is `E3919`. An owner may be held by a local, a
  field of an owned value, an element, a union's payload and a service's state, and returned. The owner is linear, as an
  open file is: a scope that holds one ends it on every path out (a block's end, a `return`, a `break` or `continue`, a
  `throw`, a handler that leaves; a failure that ends a test aside, and one in its `parallel` loop for an owner held since before the loop), returns it or moves it on, else `E3919`, whose fix writes the ends (`maxon fix`, the
  same fix as `rewrite --owners`): `x.stop()`, in the reverse order of binding, so that a service started later, which
  usually sends to the earlier ones, has ended before they are stopped. A bare `spawn W.f()` statement is an owner left unended, and a value that holds one (a
  record, a union, an array) is ended part by part, never dropped. A state that holds owners implements `Ends`, and its
  `finish` stops them (`E3956`), which runs however the service ends. The library is held to it as a
  program is. Nothing asks a service to end but its owner's `stop()`, a `requestStop()` on a handle or the owner
  (`self.handle.requestStop()` in a message) and a one-shot: no drop ends one. The owner is a word
  that holds nothing, as a handle is (the next bullet), so an end lets go of nothing. **A service's end waits for the services
  it ended as their owner**: an owner's `stop()`, and a one-shot, made by code that works for another
  service ("Which service code works for", below: the own code of a message, a factory, a `finish` or an unrun body, or a
  coroutine or a parallel loop's helper of it) make that service the parent, whose own end,
  and every `stop()`, `stopped()` and `notifyStopped` of it, come only once each such child has ended, transitively (the
  children word, `serviceChildrenOffset` in `runtime/servicetable.maxon`), and never where one never ends.
  `rt.service.adopt` answers at the stop whether a service took the child, and the compiled code waits where none did, so a
  function that a task and a message both call is right for each, also across modules. A stop in a task records no parent,
  nor does a `requestStop()`: only ownership is a tree. **So `stop()` is no wait on another party** (a message, a factory or
  a `finish` calls it, with no `E3221`), though it is a call that may park, as a one-shot is. **In a service's code the line
  after `child.stop()` cannot rely on the child's end**: a message that must act after it asks for a message with
  `child.notifyStopped(self.handle.post(Sup.Message.childEnded))`, written before the `stop()`, which consumes `child`; a
  service that has been asked to stop by then does not run that message. The one-shot `_ = spawn W.f()` is the spawn and a
  stop: a factory that runs on the service stops it as it ends, so what it sent the service is queued at the stop, and one
  that runs where the spawn is has the service stopped there; a task then waits for the end, and a service takes the child
  (`lowerOneShot` in `maxon-bin/ir/services.maxon`).
- **How a service ends** is said on its declaration by its stop policy, a clause after `is noncopyable`, `uses`,
  `implements` and `where`: `service Log has stopPolicy Drain`, `service Store has stopPolicy SavesOnly`,
  `service Store has stopPolicy self.closing`. It is the library's `Drain` or `Discard`, types of the `services` module,
  or a type of the program's own that implements `StopPolicy with S.Message` for its service `S`, named as a type with no
  fields (`E3949`, as for an enum or a union) or held in a field that the factory sets (a `var` field, `E2013`). An
  interface, in the clause or as the field's type, a type that implements no `StopPolicy` and a field that holds `Drain`
  or `Discard`, which are named as the type, are `E3947`, a field the service lacks `E3018`, and a policy that reads
  another service's messages `E3950`, as is one of the program's own on a service whose member `Message` is its own. A
  declaration with no stop policy is `E3908` at the service's name, which `fix --choices` answers with
  `has stopPolicy Drain`. Every stop gives the declared end, the owner's `stop()`, a `requestStop()` through any handle
  and a one-shot alike. Each closes the mailbox, so a later send fails with `serviceStopped`, and lets the message that
  runs end as it would. Under `Drain` the service then runs every message queued, so each reply a sender keeps is
  answered. Under `Discard` it runs none of them: each drops what it holds, or runs its unrun body, and the await of its
  reply fails with `serviceStopped`, a case of that await's error ("Stops"). Under a policy of the program's own,
  `atStop` answers for each message, once, where it would start after the stop: `StopDecision.run` is that message under
  `Drain`, `StopDecision.drop` that message under `Discard`. A message that a backlog policy shed is not asked, a
  coalesced kind is asked about what its pending word holds then, and a posted message that is cancelled or comes behind
  the end is dropped unasked. `atStop` is lent the message (`E3900`, `E2013`, `E3210` where it is passed `mutates`), is held to a requirement of an interface
  that requires service (`E3210`, `E3221`, `E3957`) and throws nothing (`E3016`). What the checker concludes follows the
  declaration and never the policy's code: a service whose policy is `Discard` or the program's own **may drop** a
  message, so every await of its replies has `serviceStopped` and its messages that need one have an unrun body. The state
  ends after the queued messages, by its `finish` where it is `Ends`. A caller that wants the queued work of a service
  that may drop it done first awaits a reply: a service starts messages in the order of the sends, so by the time it answers, it has handled what that caller sent
  before. **A stop waits for as long as the service takes.** The end waits only for the service's own work and for the
  services it stopped as their owner: no receiver slows it from the stop on ("Backpressure"). `stop()` hangs on a service whose message never returns, in a
  loop that does not end or in a wait for a socket or for standard input; no cancel ends the wait, and `Process.exit` is how
  a program leaves. `await x.stopped()` of a service that nothing stops is the runtime's deadlock report once nothing else
  can run.
- **The unrun body** is a second body of a message of a service whose stop policy may drop a message, which runs in place
  of the first where a stop drops the message: on the line of the message's `end`, `end 'write' unrun 'dropped'`, then its statements and
  `end 'dropped'`. The label is any quoted name, which its `end` repeats (`E2008`); `unrun` with no label is `E2010`, and
  `unrun` is a word only there. A message with a parameter that cannot be dropped must have one (`E3958`, at the message;
  where the declaration leaves it open, at the spawn of the instance, and a message that the instance's `where` leaves out
  is no message there); any other message of such a service may; a message of a service whose stop policy is `Drain` and a function that is no
  message may not (`E3959`). It has the message's parameters and owns
  every one of them, so it ends or moves on each that cannot be dropped (`E3919`), into a field that `finish` ends for one. In a
  generic service, a value of the service's type parameter that the body drops is bounded on the message, `where T implements
  Droppable`: a bound on the service's own parameter refuses its spawn.
  It has `self` as the message has it, `mutates self` where the message does, calls the service's methods, knows the
  message's `requires` conditions and states none of its own (`E3978`). It runs on the service's green thread, in the
  dropped message's turn, the dropped messages in the order they were sent, so the factory has run, the state exists and
  `finish` runs after all of them. It holds the service as a message does, so it waits on no other party (`E3221`) and its
  sends are held to a message's rules, and no receiver slows it for them ("Backpressure"), and a child it stops is adopted. It returns nothing (`E3005`), throws nothing
  (`E3059`, at a `throw` or a `try` with no `otherwise`) and makes no deferred reply (`E3222`), whatever its message
  returns, throws or defers, and the await of the dropped message's reply fails with `serviceStopped` after it has run.
  Of a generic service it is checked once, with the type parameters opaque. `maxon fix` writes a missing one
  (`unrun 'dropped'`) where every such parameter has exactly one way to end it, and otherwise the refusal names the
  parameter. **Only a stop runs it**: a send that a stopped service refuses gives the values back in its error; a message
  that a policy sheds runs none (its await fails `busy`), but one marked shed that the stop reaches first fails
  `serviceStopped` and runs it; a `Latest` message still waiting at the stop runs it, and one that was replaced does not;
  and **a posted message that is queued when the stop drops it runs its body** as a sent one does. One that was cancelled,
  reset or replaced, that never came, or that comes behind the service's end runs none: `Discard` runs the body
  where `Drain` would run the handler.
- **The process exits when `main` returns, as Go's does.** Nothing else keeps it alive: a service, a queued or posted
  message, a timer or ticker, a socket armed for an event or a green thread still live is cut off where it is. `main` stops
  its owners (`o.stop()`, which waits; `serving.stop(deadlineMs)` for a server) and awaits its
  promises before it returns. Every spawn gives an owner or is a one-shot, and both waits are in a task, so once `main` has
  stopped every owner it holds, the services they own have ended too. `Process.exit`, a panic and a failed test, which leaves
  the owners it held, cut services off, and `maxon-dev interp` reports a service that has not ended as `main` returns. The `finish` of a service still live does not run, and
  nothing that it, a queued message or a green thread holds is dropped or ended, a value with a destructor included; the system
  closes the files and sockets. Every write has reached standard output and error
  already, since they are unbuffered (a program's own buffer that a service holds is lost with it). The exit code is `main`'s,
  or the one `Process.setExitCode` set last before `main` returned. A panic of another thread before the exit still ends the
  process with 1. On Linux and macOS a write to standard output or error whose reader has gone ends the process by SIGPIPE
  (status 141 in a shell), whatever action of SIGPIPE it inherited, as a Go program and maxon's end; the runtime ignores SIGPIPE
  from the start, so a write to any other pipe or socket whose reader has gone fails with an error, and ignores SIGXFSZ, so a
  write past the limit of a file's size (`ulimit -f`) fails with an error; a child gets the default actions back
  (`runtime/output.maxon`, `writeProgramSlot`; `runtime/startroles.maxon`, `ignoreStartSignals`). In an executable that counts its allocations (every test's)
  `main`'s return changes only what may start, until the end of the program is decided: no message starts, and everything else
  belongs to something that has started, and goes on. A message is a service's factory, a sent message or a posted one (a timer's, a
  socket's, a watch's); one that has not started as `main` returns never starts, whether it is queued on an idle service, queued
  behind a running message or sent later, and neither do the messages behind it. These are no messages, and go on: the coroutines, green
  threads and parallel-loop parts that started code makes; the release of a message that has run, kept back by backpressure; a
  message that is only dropped, its handler never run, since its timer or watch was cancelled, its socket closed, a policy shed it, or its
  service was stopped at once or has ended; and the end of a service's state, its `finish` included, once no
  unstarted message is ahead of it. A green thread is readied as before, by an event, a timer, a reply, a message or a lock given up, and
  goes on until it finishes or parks. The end is decided when no green thread runs, is queued, is held by a debugger or is in a blocking call, and one
  last take of the events that have come readies none; the program then exits with 99 when `main` left a message or green
  thread live, as a leak does. A park never holds the end off (an `await`, a `sleep`, a mailbox, a socket, a child's or a process's
  end): a sleep not yet due or an event not yet come is cut off at that moment. A blocking call (the read of standard input, a
  file's read or write, a wait for a file's lock that another process holds, the start of a child) holds it off: the program
  waits for the call to return, and its green thread goes on from it. While one lasts, the sleeps that come due and the events
  that come still wake the others. A wait for a file's lock that the program itself holds is a park. A call that never returns
  keeps such a program from ending, as an endless loop does, and so does a call that waits for a message that has not started as
  `main` returns, since it never starts. The interpreter reports what is left live as a violation. maxon drains its services'
  queues after `main` instead. The end is
  decided once, under the scheduler's lock, and is final (`letHandGo`, `runtime/sched.maxon`): once `main` has returned and every
  processor is idle, events that have already come are taken once more, until one readies a green thread or none is left; with none readied,
  nothing queued, no thread holding events it has not queued (the event queue's claim, the hands of the takes that do not wait),
  no green thread in a blocking call whose processor the monitor took (`schedSyscallNoProcOffset`) and none held by a debugger the decision is stored, and from then on no thread is given a processor, so a later
  event never runs anything and the live count that is read, once, is the one reported.
- **A handle is an index and a generation** (`runtime/servicetable.maxon`): every service's record (its count, mailbox tail, ending and state, its gate and
  the words of its backpressure, 256 bytes) comes from the service table, whose segments are carved from the page heap
  and never go back to it, and a `T.handle` is one word, the record's index in the table and the record's generation above
  it, never the record's address. Each entry that is given a handle finds its record by one load of the table's directory
  (`rt.service.record`), a `when` on a service (each message) holds the record, and a send through a handle whose
  generation is not the record's fails as one to a stopped service, a watch through one completes at once, its stop does
  nothing, and a message posted through one holds the table's ended record, a service ended for good that no handle names,
  where it is dropped unhandled (`servicePostedHold`). A handle holds nothing: it has no copy or drop routine (`ast.valueForm`), and an interface handle's table copies
  and drops its word as a scalar's. The record's count holds the service's life hold, which its own end drops, and a hold of
  each behaviour queued on it and each posted record made for it; a stop that closes the mailbox takes the place, in the gate
  and in the same exchange, of the behaviour that it then queues to end the state (`endState`, queued for every service),
  so the service ends itself only in the release of its last behaviour, before that behaviour's thunk drops its hold, and the
  record's last drop is always a thunk's, in the drop routine of the service's handle type, which knows the state's type
  (`dropServiceRecord` in `maxon-bin/backend/routines.maxon`). The service completes once it has ended itself and every child has
  completed: its generation steps, once, and its watches are given. A record goes back to the table once it has completed and
  its last drop has run, which reuses it only once every processor that was running when its batch was sealed has picked a green thread or
  a behaviour since (`procProgressOffset`), so a sender between its compare of the generation and its compare-exchange of the gate,
  which is runtime code that nothing stops, never lands in another service; the record of a generation's last is retired.
  A record's pending words (a coalescing kind's) are freed only as it is reused, since a send that replaces a pending
  message reads them with no place taken (`servicePutPending`).
  The table keeps the records of ended services for reuse: its memory is that of the most services alive at once, 256
  bytes each (about 256 MB after a peak of a million), with those that wait out their grace and fewer than 64 that each
  processor keeps. A send decodes its handle once: `rt.service.reserve` gives the
  record where it took a place, which the message's behaviour names, and else the case of `SendError` plus 1, every one
  below the least record (`sendRecordFloor` in `maxon-bin/ir/services.maxon`). Each processor keeps records of its own, so
  starts and ends seldom take the table's lock. The table holds 64M records, and a retired record's index is never used
  again, so each one takes from that capacity.
- A call through the handle of an export or public instance method of `T` is a **message** (`E3136` for any other method): the
  service runs it on a green thread, one at a time, in the order the sends were made, so a handler that sleeps or
  is preempted still holds the service. A send fails, with `SendError`, as `serviceStopped` once the service has been asked
  to stop (see "Stops"), and as `cancelled` where its
  sender is a task's cancelled coroutine that the service's backpressure would park (see "Backpressure"); the arguments it was given are dropped with it,
  unless its kind takes a value that cannot be dropped, whose send gives them back (the next bullet). A send without `try` where nothing catches is `E3057`.
- **Which service code works for.** What a message, a factory or a `finish` runs in a coroutine, in a coroutine of a
  coroutine or in a helper of a parallel loop works for that service, as a direct call does: `self.handle` there is the
  service's, `underLoad()` gives its load, a send does not park, and an owner's `stop()` makes
  the service the child's parent. One function answers it, `messageOf` in `runtime/service.maxon` (and `messageOf` in
  `maxon-bin/dev/interp/strands.maxon`): it goes up from a coroutine to its strand's root and from a loop's helper to the loop's
  caller, until a thread that is neither, whenever it is asked, and nothing is copied where a coroutine starts. A **task** is
  a thread that works for no service: `main`, a test body, their coroutines and the helpers of their loops.
- **A linear kind** (`paramLinearity` and `linearParamAt` in `maxon-bin/ast/lacking.maxon`, `declareSendErrors` in `maxon-bin/check/functions.maxon`, `sendFailure` in `maxon-bin/ir/services.maxon`) is a message
  kind with a parameter whose type cannot be dropped, one with a destructor or that holds one (a `TcpClient`,
  an `HttpExchange`, a `Timer`), and the service is the only owner that may end it. A message is lost by any of these: a policy that
  drops it while its service is behind; a send to a service that has stopped; a stop whose policy drops it; and a posted
  message that is cancelled or fires after its service has ended. The end of a service whose stop policy is `Drain` runs
  every message queued before it, so it loses none. The return of `main` ends the process and is no such end: a message or a factory that
  has not started then never starts, and a value it holds is not ended, as one that a parked green thread or a live service's state holds
  is not ("The process exits when `main` returns", above). So `main` stops the service. A linear kind has these rules,
  which Droppable parameters do not share, so that no message is lost while the program goes on:
  - every parameter that cannot be dropped is `consumes`, a message's and a factory's (`E3966`, with the fix that writes it);
  - it names no policy but `has backlogPolicy Keep` (`E3967`, at the clause, naming the parameter and its type; `Refuse`, `DropNewest`,
    `DropOldest`, `Latest`, `PerClientFair` and a program's own all may drop a message);
  - where the stop policy may drop a message it has an unrun body, which ends the value where a stop drops the message (`E3958`, "The unrun
    body" above);
  - no posted message names it (`E3968`, beside `E3955`, at the post: a source of posted messages cancels or outlives them);
  - it is sent through an `I.handle` only where the requirement it meets takes the value as declared: a message that takes it
    through an associated type or `Self` of the interface, which each conformance binds, makes the service's handle no
    `I.handle` (`E3177`, where it becomes one), since a requirement that names such a type has no error of its own (below).

  **In a generic service** a parameter of a message or a factory is one of three (`ast.Linearity`). It is **certain** where it
  is or holds a value with a destructor whatever the type parameters are: a `Both with T` of a `T` and a `Token` is, and each
  rule above is told at the declaration. It is **open** where it is not certain and is built from a type parameter that nothing
  says is droppable: a `Crate with T`, unless the type or the kind's own `where` says `T implements Droppable` or `Copyable`, or
  the type says `T implements sendable`, which admits no type with a destructor. A parameter that is `T` itself is never open,
  since a spawn refuses it unbounded. Every other is **droppable**. What is open is judged at each instance, where only certain
  and droppable remain:
  - `E3966`, `E3967` and `E3958` at the spawn of an instance whose type argument makes the parameter certain, at
    a spawn in generic code at each instance of that code, naming the instance, the parameter and its type there. Of the
    factories, the one the spawn calls is judged, a factory's own type parameters among them. An unrun body of a generic
    service is checked once, with `T` opaque, as any generic body is;
  - `E3968` at the post, at the instance of its handle, and `E3177` where the handle of such an instance becomes an `I.handle`,
    in generic code at each instance of that code.

  A message whose own `where` the instance does not meet, each bound judged as a send judges it (`E3017`), is no message of
  that instance: it is neither sent nor posted there, and none of these rules holds it. A bound that asks an interface that
  is no capability is met only by a conformance the asking module sees, so a module may send a message that the spawning
  module did not have: a send of a kind with such a bound is judged for `E3966`, `E3967` and `E3958` too, at the
  instance of its handle.

  Its send is not dropped when it fails but handed back: **the send's error** is a union the compiler makes for the kind, named as
  maxon's is, `Sink.take.sendError`, with the cases of `SendError`, `serviceStopped(token, label)` and `cancelled(token, label)`, each
  of whose payload is every argument the send was given,
  in the order of the parameters, moved into it where the send fails (`rt.service.reserve`, while they are still in flight), so
  the error owns them. It is an owned value that cannot be dropped: a `try` that names the error, `otherwise (e)`, ends it by
  `match consumes e` with an arm that ends each value, or moves it on; a `try` that drops it unnamed (`otherwise ignore`, a value,
  `if try` with no name) or a handler that leaves it holding them is `E3919`, as any such value is. A kind with a reply fails
  its send with the same error, and its await with the handler's own. The senders of other kinds are as before, `SendError`, with
  no arguments.

  **An open kind of a generic service has the same error**, `Keeper.take.sendError with T`, with the same cases and payloads at
  every instance, so code generic over `U` names one type, `Keeper.take.sendError with U`. At an instance whose arguments can be
  dropped so can the error, and `otherwise ignore` is legal; in code where `U` is not known to be `Droppable` it is `E3919`, as
  at a type with a destructor. The exception is an open kind that names a policy other than `Keep`: every instance of it that
  can be spawned has arguments that can be dropped (`E3967`), so its send fails
  with `SendError`, or `SendBusyError`. So does a kind whose own `where` says its type arguments are droppable.

  **A requirement's send error.** A requirement of an interface that takes, as declared, a value that cannot be dropped has an
  error of its own too, `Taker.take.sendError`, with the cases `serviceStopped` and `cancelled` of its parameters, which the interface's
  module makes in the same pass as its services' (`declareSendErrors`): a send through `Taker.handle` fails with it, whichever
  service is behind the handle, the stub of each service's table (`ir.handleTable`) moving its own arguments into it, which
  the conformance holds to the message's parameters, type for type and convention for convention (`check.witnessMatches`).
  An interface that extends `Taker` names the same error, `Keeper.take.sendError`, wherever the two are declared, since a
  name of the module's own is looked for in the interfaces' declarations, whose requirements the declare stage reaches in
  source order (`check.requirementDeclarers`), and a diagnostic names the error by the interface that declares the
  requirement; a requirement that two interfaces it extends declare has no such name (`E3114`, as a send through its handle
  is), and a typealias of the module names none through an interface whose `extends` clause names a typealias, since its
  parents are declared after the typealiases (`E2015`). A requirement that is static, has type parameters of its own, or names an
  associated type or `Self` in a parameter (`check.isSendRequirement`) has none, since no send through a handle reaches the
  first two and the error of the last would differ for each binding: its send through the handle fails with `SendError`,
  and a message that meets it and takes a value that cannot be dropped is `E3177`, of a generic service where the handle of an
  instance at a type with a destructor becomes the interface handle. One place answers what a send fails with,
  `ast.sendErrorOf`, for a message at the instance it reaches and for a requirement, and one predicate,
  `ast.givesArgumentsBack`, whether that error holds the arguments; every send that fails with its arguments in flight fails
  through one constructor, `ir.sendFailure`.

  **The error is named in a type**, as maxon names it: `Sink.take.sendError`, or `lib.Sink.take.sendError` from another module, in a
  `throws` clause, a parameter or a result, and a requirement's as its interface's, `Taker.take.sendError` or
  `lib.Taker.take.sendError`. A function that sends the kind declares `throws Sink.take.sendError` and
  propagates the error with a `try`, and its caller ends the arguments it holds by the same rule (`E3919`). A name that no error
  answers to is `E3011`, with the reason: the service declares no such message or the interface requires none, the function is
  no message, the requirement is one no send through a handle reaches or one that names an associated type or `Self`, or the
  kind has no error of its own, since it takes nothing that cannot be dropped, or only what a policy lets it run
  with where that can be dropped, and it fails with a built-in error, `SendError` or `SendBusyError` (where maxon makes
  an error for every kind). Which of the two a kind that replies fails with is its policy's to say, so while such a
  message's backlog policy is itself refused the refusal names neither. Where it is `SendError`, `maxon fix` writes that over
  the whole name, its type arguments with it, unless the bare name there is another declaration's or a module's, a comment
  stands inside the name, the name is all that a `typealias` names, or the message's backlog
  policy is itself refused. A `typealias` that is all of a member of a service is `E2015`, naming the member to write in its place, unless
  the name itself is refused. A word after
  a message other than `sendError` and `awaitError` is `E3011`, naming those two. The type arguments after the name are the
  service's (above): `Box.take.sendError with Small` is the error at that instance, the error of a message no parameter of which
  names a type parameter one union for every instance. The service's own module
  makes the error once its headers are all declared, since only then is a kind known to take such a value, so a header may name it
  before: where a name of a service of the module is resolved, `allocMemberShell` makes the union empty (`PendingMember`), a
  shell of the declare stage's segment like the types of the declarations, generic where the message's parameters, as they are
  written, name a type parameter of the service (`check.declareGenericSends`, `ast.sendErrorIsGeneric`), and `declareSendErrors`, which runs at the end of the
  declare stage's headers, gives it its case (kinds that take the error of another are found by a second pass) or refuses the
  name, and forgets what the module learnt of which types can be dropped meanwhile. A module that names the service reads the
  message's entry (`sendError`), which its declare stage wrote, so the error is made only in the declare stage of its module, in a
  declare-stage file, and a typealias of another module's error is `E2015`, since the typealiases come before that module's declare;
  a typealias of the module's own is fine. The name is no text of its own: the error is made from the message's declaration, so
  the build cache's surface digest and keys of the module already hold it, in the shown text that names the message and the types of its
  parameters, and in the surface digests of the modules that declare those types. A library author who passes an `HttpExchange` to a
  connection's message writes the parameter `consumes`, the kind with no policy or `has backlogPolicy Keep`, and a handler at each send, or a
  function that throws the error.
- **Backpressure** is the runtime's, Pony's (`runtime/service.maxon`), and no program chooses a number. A service is
  behind while a send finds a turn's worth (64) of messages on it that are queued or on their way to the queue; once a turn
  of its messages ends at 64 with more than half a turn (32) left, sent and posted, until a start leaves 32 or fewer; and while it is muted.
  That is what "behind" and "catches up" mean here, for `underLoad()`, for the backlog policies and for a send, which a task may also have to
  wait its turn for (below). The count and the
  flags are in the gate that every send compare-exchanges already, so one comparison of it lets a send to a
  service that is not behind through. A service that sends to one that is behind is listed on it, on each such receiver however many there
  are, and muted at the end of a handler: it keeps its record and runs no next message until every one of them has let it go, and nothing waits
  inside a handler or holds a green thread meanwhile. A listed service that is behind itself, or has senders waiting on
  it, drains on until it has started what it held as its drain began, and is muted then, whatever has come since; it is behind as long as it
  drains, whatever is left. So it is not stopped while overloaded but cannot pass on a refill, and its own timers and sockets, whose messages
  nothing slows, do not keep it sending: they wait while it is muted, one message queued at most for each. Receivers that let the service go
  before its drain has ended leave the end where it was. A task (main, a coroutine or a loop's helper of one, a `when` that is no message) parks at the send instead, with its message made, and
  whoever lets it go queues that message, as the receiver of a Go channel takes the value of the oldest sender that waits; so the messages of the
  tasks let go are handled in the order they waited, whichever task runs on first; a coroutine or a loop's
  helper of a message parks nothing and lists its service, as the message's own code does; and a service's sends to
  itself never slow it. A slowed sender waits
  until the receiver has started what was counted ahead of it when it was slowed (its mark: the messages started, the
  places of the gate that are queued or on their way, and the posted messages queued, read under the lock of the
  receiver's list), or until its queue empties. Where only tasks wait, they go the oldest first, at a pace, so that each
  finds room for its share before it waits again: the oldest as 32 messages are left, as its mark is passed or as the queue empties, and
  the next no sooner than the receiver has started the sent messages queued then, 32 at most, and one more, unless the receiver has fallen
  behind since and catches up. So a task goes once what was
  ahead of it has started and the older tasks have gone, each at most 33 starts after the last. While others wait, a task sends about two microseconds of the receiver's time, its share, and then waits its turn behind them, whether the
  receiver is behind or not: the tasks of a slow service send by turns, a message each where one takes more than a microsecond, and none waits while
  another fills the queue again and again. What a task sent beside others counts to its share whichever services it sent to, since one last let it go, so a
  task that sends several slow services by turns fills none of their queues while it has the processor. The share is in messages, at least one, by the receiver's speed, which the runtime reads the clock for
  as it lets tasks go, once in 32 messages at the most; from 33 messages on it is no limit. So tasks beside each other send a quick
  service a few messages at a time, and one that handles 33 or more in two microseconds for as long as they find room. As many of the oldest go at once as fill the pace by their shares, and where too few wait to fill it, each has an equal part
  of it. A task that is to wait its turn at a receiver that holds no message goes on. Where a service waits too, no task has a share, and a start lets go
  every sender whose mark it has passed, and an empty queue all of them. A service that is muted lets its own
  senders go, which is what keeps any cycle of muted services from closing, in order, 64 at a time. A service that is closed by a stop (see
  "Stops") lets every sender it slows go at once, as Go's `closechan`
  readies a channel's waiters (the last one readied runs next, where it is a task), and slows none after. Nor does any receiver slow it from the moment it is asked to stop: one that had muted it lets it go then, and what it still runs (the messages a `Drain` stop runs, unrun bodies, `finish`) sends as before, each send queued once and in order. A closed mailbox takes no more, so there is no source to slow. A cancel of a task's coroutine parked at a send ends its wait, taking it
  off the receiver's list as Go's `dequeueSudoG` takes a cancelled `select`'s waiter off a channel, and the send fails
  with `cancelled`, its place given back and its arguments with it where its kind gives them back; a send of a task's
  cancelled coroutine that would park fails so too, its place given back. A cancelled coroutine runs on to its end, and a send of it that would not wait is queued, so it may still
  end a linear value by sending it. So a service that never gets ahead of its own
  posted messages (timers re-armed in their handlers faster than it runs them) lets a sender go once it has worked
  through what was ahead of it, where its queue never empties; it stays behind while more than 32 of its messages are left, so `underLoad()`
  and the policies see it so. A service listed on another lets its own senders go only by its mute, which comes within what it held, or by its queue
  emptying, and a listed service's send to a receiver that it is listed on moves its mark there, and the service behind whoever was slowed since, so that
  each of those goes at its own mark while the service sends on. So the tasks that send to a service which its timers keep busy, before a slower one, have
  their turns: each waits for the slower one as the service does. The places of slowed tasks whose messages are not queued yet are a second count in the gate. They make no service behind, so `underLoad()` and
  the policies leave them out as well: a service with a short queue has room for work, though tasks take turns at it. What such a place says is
  that a task waits, so that another has only its share. A mark leaves them out too: such a task may
  park after one that reserved later, and a mark counting its place would wait for a message that waits for it. The queue is bounded in messages: the bound
  of its sent messages, below, plus the posted messages outstanding on it, one for each armed timer or ticker, socket arm
  and watch of a stop, which are never slowed. The sent bound, whatever the speeds where one task sends: main and a slow
  consumer, 65; main, a relay and the consumer, 66 at the relay and 132 + P at the consumer (2 x 64 + 4 + P, where P is the most posted messages
  queued on the relay at once, one at most for each of its timers, sockets and watches: a relay that drains
  on is behind, so main is slowed and stays parked until its mute, and it passes on only what it held, at
  most 66 and P; derived as 2 x 64 + 3 + P), and, once the relay is closed, 132 + 2 x P at the consumer, what the relay's `finish` sends and one for each
  posted message that comes as it is closed; a relay that N tasks send to, 64 + 3 x N - 1, whatever posts to it; N tasks and a slow consumer only
  they send to, 64 + 2 x N - 1, a task let go having every message it sent before started, so that it holds at most its
  last one queued and its next one parked, besides the 64 that a send may find. A message still on its way to the queue as its sender is let go (overtaken by
  posted messages) adds nothing: each bound counts a sender's one place on its way already. A message whose parallel loop
  sends from several parts at once has one place of each other part on its way besides. The header of
  `runtime/service.maxon` derives each. A relay that sends to several receivers has the same bound, and each of them that of a lone consumer,
  whatever the others hold and however slow they are, since each that is behind holds the relay: the slowest sets its speed, and a receiver that
  never comes back from a call holds it for good. A program that wants the others served meanwhile names a policy that drops, replaces or refuses on the
  message it sends that one. `h.mostQueued()`, in the library tier, is the most messages a send to
  the service found on it with its own, the parked ones of slowed tasks among them, exact once past 64, which tests hold the bound to. An executable run with
  `MAXON_COUNT_SLOWED_SENDS=on` counts its slowed sends (those that found their receiver behind, a closed service's among them) and writes `slowed sends: N` on standard error once everything has
  finished (a measurement aid; off, which is any other value, a slowed send reads one word more and no other send anything). The interpreter models the same rules, with
  a turn of 1 to 4 messages drawn from the seed, and a service muted with nothing left to unmute it is a deadlock while main
  waits. Its oracles of backpressure (`maxon-bin/dev/interp/oracles.maxon`) check every run that sends: every message whose send
  succeeded is handled exactly once; each sender's messages to a service (a service's from all its handlers, a task's) are
  handled in the order sent; a run never stops with backpressure alone holding it, every waiting thread a task parked at a
  send, with services muted or tasks so parked, and no closed service is left listed on a receiver or muted once a step
  is over, and no sender waits past its mark on a service that runs on, but for the pace of the tasks, and a listed service is muted within what it
  held (progress); and the most a service held stays within the bound above for
  the shapes it is stated for, for every sender, whatever posts to it, of the messages sent alone, since it is read from the gate, which counts no posted one: a
  service that sends to none and that only tasks send to (the parts of a task's parallel loop among them), the
  turn and two per task, less one; a relay of tasks to others, never to itself, the turn and three per task, less one; each consumer that such a relay of one task alone sends to,
  one message a handler, two turns, 4 and the most posted messages the relay held at once, and, where the relay was closed, one more for its `finish` and one for each posted
  message it started since, the bounds the header proves. The interpreter lets slowed senders
  go as the runtime does, with half its drawn turn, 0 for a turn of 1, in place of the 32, and hold each start to the ground
  of what it does (release ground): it lets a slowed sender go only where the sender's mark has passed, or, where tasks alone
  wait, where that half turn or less is left, and a start of a service listed on another lets none go and leaves it behind.
  An oracle that fails is an internal
  error that names it, the seed of the schedule and the standard input, never a report of the program; the fuzz lanes take
  the failures as data, each with its oracle, and fail the run with them. `fuzz --services`
  runs the brute force of them over services that drain and services that discard, and counts that each linear value it sends
  to a service that stops is ended exactly once (see "Tests" in COMPILER.md).
- **Backlog policies** (`stdlib/services/Backlog.maxon`, `maxon-bin/check/policies.maxon`, `lowerPolicySend` in
  `maxon-bin/ir/services.maxon`): a message kind says what becomes of its work while its service is behind by naming a policy
  in a clause of its header, `export function handle(request Request) returns Response has backlogPolicy Refuse`; a kind that
  names none, or `Keep`, compiles as it did, and its senders are slowed. A policy is a type that implements the library's
  `BacklogPolicy with Api.Message` in its declaration (an extension gives no type a policy, nor its `admit` or `shed`:
  `E3994`, "Extensions"), whose `static function admit(arrival Arrival, message Api.Message) returns Admission`
  runs at the send, only while the service is behind, sees `arrival.count` (the messages the service holds, those of senders parked at it among them),
  `arrival.turnSize` (the runtime's turn) and the message, and keeps no state, so a program writes its own and tests it as a
  plain function, making a message as `Api.Message.handle(request)`. `BacklogPolicy` and `SheddingPolicy` require service
  ("An interface that requires service", below), so `admit` and `shed` wait on no other party (`E3210`), call only what the
  check sees (`E3221`) and send only kinds that name a policy (`E3957`). Its answer is `queue` (the message
  is queued and its sender slowed), `refuse` or `discard` (it is not handled and its sender is not slowed: a message with
  a reply fails its send with `busy`, any other is dropped with what it holds), or `replacePending`. The library's menu
  is `Keep`, `Refuse`, `DropNewest`, `DropOldest` (see "Shedding") and `Latest`. `Latest` implements `CoalescingPolicy`, whose kind has a pending word
  in its service, after the service's own words, which only such a type reserves (`rt.service.newPending`): a message of
  the kind sent while its service is behind waits there in a box of its arguments, with a place in the mailbox that
  never slows its sender, and a later message of the kind, behind or not, replaces it and drops it (one atomic exchange),
  so only the newest that has not run is handled, at the place in the queue of the first it replaced. The send of a kind
  with a policy takes its place by `rt.service.tryReserve`, which is `rt.service.reserve` while the service is not
  behind, so it costs what any send does then: a plain send's IR is unchanged. `has backlogPolicy` on a function that is no export
  instance method of a service's body is `E3946`, a type that implements no `BacklogPolicy` `E3947`, one that reads another
  type's message union `E3950`, any policy but `Keep` on a kind that takes a value that cannot be dropped `E3967` (at the declaration, or of a
  generic service at the spawn of the instance: "A linear kind" under "Services"), and `Latest`, `DropNewest` or another
  coalescing policy on a kind with a reply `E3948`, since the reply would never come; a shedding policy on such a kind is
  answered `busy` at the sender's await (see "Stops"). A send of a kind with a reply and a
  policy other than `Keep` fails with `SendBusyError`, `serviceStopped`, `cancelled` or `busy`, which its sender handles; every other
  send's error is `SendError`. `underLoad()`, the library's, is whether the service the code works for is behind ("Which
  service code works for"), for a handler that does cheaper work then, and false in a task. The interpreter models the same (its pending words, a
  queue bound one message longer for each), and its oracles hold under every schedule; `fuzz --services` sends the walks
  of each graph as a kind of each policy of the menu in turn, and of a policy with state of its own.
- **The message union** (`messageUnionDecl` in `maxon-bin/syntax/parser.maxon`, `arrivingMessage` in `maxon-bin/ir/services.maxon`):
  every service has `T.Message`, except one whose own body declares a member `Message` and none of whose messages names a
  policy (`ast.declaresMessageUnion`); posting to that one is `E3954`. A service that has the union takes no other member
  `Message`: one that an `extension` adds, of any kind, is `E3006`, as one that the body declares is where a message names
  a policy (`check.verifyMember`). It is a union the parser declares with a case for each of the service's message
  kinds, its export and public instance methods in source order, whose payload is the message's parameters, so `Api.Message` of
  `handle(request Request)` and `data(sample Sample)` is `handle(request Request)` and `data(sample Sample)`. A policy reads
  a message by matching on it (`match message 'm'`, `handle(request) then ... request.client ...`). It is named
  `Api.Message` wherever a type is written, and `Api.Message.handle(request)` makes one, for a test of a policy's admit. The
  interfaces are generic over it (`BacklogPolicy uses Message`), so a program's own policy for its own service implements
  `BacklogPolicy with Api.Message`, and a library policy is generic, `type DropOldest uses Message implements
  SheddingPolicy with Message`: `has backlogPolicy T` that names a generic policy bare is the instance at the message union
  of the type it is written in, `has backlogPolicy DropOldest` is `DropOldest with Api.Message`, and a field that holds one names it,
  `var fair as PerClientFair with (Api.Message, ByClient)`. `CoalescingPolicy uses Message extends BacklogPolicy with Message`
  passes its parameter on, so a coalescing policy writes `implements CoalescingPolicy with Message` alone. The message union of a
  generic service takes the service's type parameters as its own, as its request union does: it is named at an instance,
  `Box.Message with Small`, inside the service `Box.Message` written bare is the union at the service's own parameters, and named
  through a typealias of an instance, `SmallBox.Message`, it is that instance's in a type. A case made of the union is of the
  instance its place expects, as a post expects its handle's, and its payload is typed as that instance declares it. Written
  after a typealias of an instance, `SmallBox.Message.put(x)`, a case whose payload mentions a type parameter is that
  instance's, inside the service as outside it, and types what its values leave open, a message that nothing types among
  them: a value of another instance is `E3005`, and so is a place that expects
  another one at a parameter the payload mentions (`check.messageInstance`). A place that holds an open message at a parameter the payload mentions expects no instance. The parts
  of a literal (an array's elements, a map's keys and values), the branches of a conditional, the arms of a `match`, a
  `try`'s result and its `otherwise` value, and the arguments one type parameter is inferred from are joined whatever their
  order and depth, inside arrays, tuples, maps, function types and the arguments of any generic: an instance that one
  part names types the open parts of the others, their payloads included (`[[Box.Message.put(Tag.make())],
  [BoolBox.Message.put(Tag.make())]]` is of `BoolBox`'s instance, in either order). Parts that name two instances are refused,
  naming both (`E3005`; `E2028` at a conditional expression, `E3059` at a `try`). A variable already made open is not
  changed: a variable, a field or a collection that holds open messages takes none of an instance, `E3005`. A closure
  written among the parts is typed by the result they join at, where its parameters join theirs, each at the narrower of the
  two; a variable that holds one keeps the type it has. Beside a value of an interface generic over messages, one of another type is boxed into it, as
  where the interface is stated. A case whose payload mentions none is of any instance, after a typealias as after the bare
  name. Written after the bare name where the place expects none, a case is, inside the service, of the union at its own
  parameters; anywhere else the payload values that have a type of their own fix
  it, and a parameter that none names stays open: it is erased (`Builtins.erasedTy`, "Limits"), as those of a case whose
  payload mentions none are after a typealias of an instance too, so `Refuse.admit(arrival, message: Box.Message.told("x"))` asks a policy with no service
  there, and every such message is one type, which a diagnostic writes `Box.Message`, since nothing a program writes says what is open of it. A
  union no message of which names a type parameter is one type at every instance (`TypeEntry.sharedArg`), written `Box.Message`
  in a diagnostic. Of any other, an open message goes where an instance's is wanted, a post of it among them, where no message
  holds a value of a type parameter (`Tag with T` whose fields name none, a handle; `TypeEntry.takesOpen`): it holds nothing of
  the argument, and its words and drop are those of every instance. A message of an instance goes to no other, since the tag or
  the handle in it is of that instance's arguments, and a collection of open messages is no collection of an instance's. Where
  a message does hold such a value, a post of an open one is `E3954`; a constant holds an open message, and the service's own code reads it at the service's
  parameters (`check.messagesHere`), since nothing in it names one. A send hands a policy, and a post delivers,
  the union at the instance of the handle it goes through. A policy is lent messages and never owns one: admit's `message` is a `let`
  parameter of what its sender still holds, and `pending.message(i)` `returns borrowed`, a place in the queue, so keeping
  either, in the policy's state, in a collection or by passing it on to own, is `E3900`, and `.clone()` makes a copy that
  is the policy's own. The union is always a box (`ast.unionForm`), laid out as a message's behaviour holds its case and its
  arguments, so the value a view lends is the behaviour's own words, with no copy or allocation, and the one admit is lent is
  a frame area of the sender's that borrows the arguments, made only once the send found the service behind: neither a plain
  send nor a send of a kind with a policy to a service that is not behind makes one, and a union that nothing names adds
  nothing to the executable. maxon's companion `T.request`, a union of the same cases with the first message at 0, and its
  `T.request.unionCases` are declared by nothing: the compiler makes them. The union is a type of the service's own module, made with the
  service's before any type is resolved (`project.allocRequestShell`, `TypeEntry.requestUnion`) and given its cases once the module's
  messages are declared (`check.declareMessageCases`), so every module that names it has the one type; the defaults of the module's fields are typed after
  that (`check.declareDefaults`), so one may name the union, its `unionCases` or an error of a message whichever is declared first; its `unionCases` is
  that of any union the compiler makes (above, **`unionCases`**), the text of a string makes none, and a service whose body
  declares a member `request` has neither, while an `extension` that adds one to a service that has them is `E3006`. A message may take the request union of its own service, or of one whose messages take
  its own, in a container (`consumes earlier Array with Store.request`), behind the error of another kind's send, or directly
  where another message makes a request without one; where no request can be made without another first, it is `E4014` at
  the parameter, as a declared union every case of which holds one is. A message that takes the error of its own send is
  `E4014` too, each case of that error holding its parameters. The request union of a generic service takes the service's type parameters as its own,
  so it is named at an instance, `Box.request with Small`, a case made of it infers the instance from its payload as any
  generic union's does, and `Box.request.unionCases` is one enum for every instance; its payloads are the parameters alone,
  where maxon's add a `__reply` slot to a kind with a reply. The library's `PerClientFair` (`PerClientFair.create(ByClient.make())`,
  a field of the service) is fair to the clients of a service that is behind: it sheds the oldest messages of each client
  that holds more than its share of a turn, the client named by the key it is given, a type that implements `ClientKey`, an
  interface that requires service whose `clientOf(message Message) returns Count` reads the message's arguments, as `ByClient`
  does for `Api.Message`; `PerClientFair uses Message, Key ... where Key implements ClientKey with Message`.
- **Shedding** (`SheddingPolicy`, `PendingView` and `DropOldest` in `stdlib/services/Backlog.maxon`, `startShedding` in
  `maxon-bin/ir/services.maxon`, "Shedding" in `runtime/service.maxon`): a policy that also implements `SheddingPolicy` has
  `function shed(mutates self, pending PendingView with Api.Message)`, which runs on the receiver, single-threaded as a handler, at
  the start of a message while the service is behind, once for the messages queued since its last view ended, so each
  message is in one view at most. Its `pending` holds the queued messages of the kinds that name the policy, the oldest
  first, from the one that starts up to the newest queued when the first view of that start was made: `pending.count` of
  them, `pending.turnSize`, `pending.message(i)` (the message, lent where it waits), `pending.age(i)` (how long the message
  at `i` has waited in the queue, as `clock.DurationNanos`, measured against the monotonic clock snapshot taken when the view
  opens), `pending.shed(i)`, `pending.keep(i)` and
  `pending.isShed(i)`, which fail with `indexOutOfBounds` past `count`. A message marked shed is not handled: its behaviour drops what it holds when it reaches the head, and it keeps
  its sender's order. `DropOldest` queues every message and sheds the oldest of its kinds until a turn of them is left. A
  policy with state is a field of the service that its factory sets, named by `has backlogPolicy self.field` (`E3018` for a field
  the type lacks, `E3947` for one whose type is no policy); its `shed` changes that field and no other, so a field that
  holds a shedding policy is a `var` (`E2013` for a `let` field). A shedding policy named as a type is a `type` with no
  fields, of which the compiler makes a value for `shed`: one with fields, an enum, a union, a type with a destructor or a
  `service` is `E3949`. A policy that is both a CoalescingPolicy and a SheddingPolicy is `E3951`: a
  message of a coalescing kind waits in its kind's pending word, which the next send replaces, so no view could lend it. A
  shed message with a reply answers `busy` at its sender's await (see "Stops"). A message's policy is declared once every
  type of its module is, so a policy may be declared after its service. Every behaviour of a type with shedding kinds holds
  a mark word as its first capture (its kind's policy, and whether it is shed), a monotonic enqueue timestamp as its
  second (captured via `rt.service.now` after reservation for kinds with a shedding policy, `0` otherwise), and its case of
  the message union as its third, the service a horizon word after its pending words, and its messages start by
  `rt.service.shedStart`: a load of the horizon and of the mark, and, where the service is behind, the views, each an array
  of the queued messages of its policy's kinds that lends each from the behaviour's case on (`rt.service.viewMessages`),
  snapshots the monotonic clock via `rt.service.now` right after `rt.service.viewOpen` returns (so `pending.age(i)` reads
  the queued timestamp through `rt.service.viewEnqueuedAt` against that snapshot), and gives them back before it is dropped
  (`rt.service.viewClose`), followed by `rt.service.shedEnd` to clear the horizon if the view ended at the starting message; a type with no shedding kind holds none of these and starts its messages without `shedStart`.
  The interpreter models the same: a service is behind where the runtime's rule finds it so at the turn limit the run draws;
  a view's messages are boxes whose cells hold the behaviour's arguments until it is closed; `rt.service.now` reads its
  simulated clock and `rt.service.viewEnqueuedAt` reads the queued behaviour's enqueue timestamp capture; its oracles count a
  shed message as delivered once, in its sender's order. `fuzz --services` sends walks as kinds of the library's
  `PerClientFair` and of a program's policy that reads their hops in admit and shed.
- **Fed from outside** (`verifyFirstHops` in `maxon-bin/check/policies.maxon`): a kind that a post names,
  `h.post(Conn.Message.readable())` or `h.post(Sup.Message.childStopped(id))`, is fed by a source that cannot be slowed, the
  event queue or the end of a child, so the work its handler passes on must say what becomes of it while its receiver is
  behind. A send made in the handler of a posted kind, or in a function of the module the handler calls, walked as the
  wait inference walks (each call at its type arguments, so a call through a bound of a type parameter reaches the method
  of the type argument the instance gives), is a first hop, and the kind it sends must name a policy: any `has backlogPolicy T` or `has backlogPolicy self.field`,
  `Keep` included when written (`E3957`, with the menu of the library's policies, one line each, or, for a kind
  of the standard library, which the program cannot give one, with the way round it: a kind of its own that names a policy). The error stands at the
  post, which lets the source in, once for each kind with no policy that the posted kind's handler reaches, in the order of the kinds'
  names: several sends of one kind are one error, since one line at the kind mends them all, and two posts whose handlers reach one send
  are two. It names the kind, and the function that sends it, or the first of another module that is called on the way. A function
  of another module is judged by what its module's check published (`ast.CallFacts.unpoliced`, beside `partyWaits`: every kind
  with no policy it sends, by its body or its calls); the receiver's policy is read from
  its kind's declaration, so neither the rule nor the place and count of its errors turns on the modules that the sends lie in. A kind is posted where a post
  names it, as a case of the union (`Sup.Message.childStopped(id)`) or, for a value of any other form, every case of the
  union. Only the first hop needs a policy: a send in the
  handler of a first hop's kind is a second hop and needs none, and the posted kind itself names none (the runtime
  coalesces its posts). Neither an unrun body nor a `finish` is judged: each runs only as its service ends, an unrun body at
  most once for each message queued ahead of the end, and a closed mailbox takes no more, so nothing feeds them without
  end. `E3948` and `busy` apply to a first hop's policy as to any. A function value passed to a call is
  judged where it is written, as for waits (the bullet "Holders never wait"): a closure's sends are the handler's own, and
  a function named there is one the handler calls. A call through any other function value or an interface, whose target
  the check cannot see, is taken to send nothing, unless the interface requires service, whose requirements are held to
  this rule where each is met (the next bullet).
- **An interface that requires service** (`interface Route requires service`, after the `extends` and `where` clauses;
  `verifyRequirements` in `maxon-bin/check/requirements.maxon`): every method that meets one of its requirements meets the rules of
  a message of a service that a source outside the program feeds, so a message may call it through a value of the interface,
  which a router of routes does (`E3221` refuses a call through any other interface). It does not make the type that
  implements the interface a service: the type is declared with `type` as ever (or is an `enum` or a `union`), and nobody
  spawns it. Only the methods that meet a requirement are held to the rules; the type's other methods are not, unless a
  requirement's method calls one. At each conformance, checked in the module that declares it once its bodies are checked, and
  refused there (at the type's name, or the extension's) whichever module declares the method,
  each such method (the type's own, or one that an extension adds; one of another module is judged by
  what its module published, `ast.CallFacts.partyWaits`, `unseen`, which says a wait on another party is a call the check cannot
  see into, so that the method is refused for that in the words of the rule it breaks, and `unpoliced`):
  - waits on no other party: it keeps no reply, starts no service whose factory throws, and calls no function that may
    (`E3210`, maxon's code for a requirement that waits, which maxon refuses of every requirement), though it may sleep and do
    I/O;
  - calls nothing the check cannot see into: a call through a function value, through an interface that does not require
    service, or of a method of a type parameter that stays one is `E3221`, as it is in a message; a call through an interface
    that requires service is not one. A method that breaks this rule and the one before is refused for this one, whichever its
    walk meets first;
  - sends only kinds that name a policy, `has backlogPolicy Keep` among them (`E3957`, once at each conformance for each kind, as for a posted
    kind's first hops at the post):
    its own sends, those of the module's functions it calls, and, for a function of another module, what that module
    published. A send through an `I.handle` names no policy and is refused.

  A call of a requirement of such an interface, through a value of it or a bound `where T implements Route`, may sleep or do
  I/O and nothing more (`noteCall`): it adds no wait on another party and no send. The flag is part of the interface's
  declaration (`ast.TypeEntry.requiresService`), so a module that names the interface reads it from there, and of the public
  text that the build cache's surface digest of a module digests (`ast.Surface`), whose header line holds it. It holds for the
  requirements that the interface declares, and for those that an interface extending it inherits, but an interface that
  extends it holds the requirements it declares itself to it only by saying so. A generic type's conformance is judged once,
  at its declaration, where the methods of its type parameters are not seen: a requirement's method that calls one is
  `E3221`, and one that calls none is accepted for every instance. A requirement's `requires` clauses bind the method that
  meets it as any interface's do ("A function may state preconditions"): where that method is a message of a service, every
  send of it and every case of the service's message union prove them.
- **Stops** (`declareMessageErrors` in `maxon-bin/check/functions.maxon`, `lowerServiceOwnerStop`, `startStopping` and
  `dropUnhandled` in `maxon-bin/ir/services.maxon`, "Stops" in `runtime/service.maxon`): a service ends as its declaration
  says ("How a service ends" under "Services"), whoever asks: its owner's `o.stop()`, a `requestStop()`, or a one-shot.
  **`requestStop()`** is every `T.handle`'s, `I.handle`'s and owner's, and `self.handle.requestStop()` asks a message's own
  service: it closes the mailbox and waits for nothing, and the owner still has to call `stop()`. The message that runs
  as the service stops ends as it would. A `Drain` stop lets the queued messages run, as maxon's shutdown does, so a
  reply always comes; a message that is dropped is not handled, but drops what it holds, the box of a pending word
  among it, or runs its unrun body, and fails the await of its reply with `serviceStopped`. Every stop lets the service's
  slowed senders go at once and slows none again, and from then on no receiver slows the service (see "Backpressure"); the
  shedding horizon of a service whose stop policy is `Discard` that has stopped is never read again.
  **The entry and the prologue follow the policy.** A `Discard` stop is `rt.service.stopNow`, which drops every queued
  message. A `Drain` stop and that of a policy of the program's own are `rt.service.shutdown`, and under the latter each
  behaviour asks `rt.service.stopAsked` (the gate's closed bit) as it starts, lends the message to `atStop` where it
  answers true, and on `drop` calls `rt.service.stopDropped` before it drops what it holds or runs the unrun body. **A stop's end is watched or waited for**: a task that wants the end of a service that another
  party stops writes `await x.stopped()` and then `x.stop()`, since a `stop()` alone asks for the end itself.
  **A stop is asked about** with `h.isStopRequested()`, a `bool`, on a `T.handle`, an `I.handle` and an owner;
  `self.handle.isStopRequested()` asks a message about its own service, so a long message stops itself cooperatively, as on Go's
  `ctx.Err()`. Its answer by the state of the service:

  | the service | `isStopRequested()` |
  |---|---|
  | running, idle or overloaded | `false` |
  | `stop()` or `requestStop()` called, the service not ended yet | `true` |
  | ended, a handle kept since before the end included | `true` |

  `true` is final; `false` may be out of date as soon as it is read. `true` does not say that `h.stopped()` has completed:
  queued messages may still run. A caller that reads `true` also sees what came before the stop. A one-shot is stopped as
  its factory ends, so its messages read `true`. It is no wait (it reads the record's generation and then its gate, takes no
  lock and leaves nothing on the service), so a message, a factory or a `finish` calls it, where an `await` of `h.stopped()`
  is `E3221`. A message that loops until a stop starts none of those queued behind it, so a task that sends the service more
  may be slowed for good before it asks for the stop; and a coroutine that loops so without a yield keeps the strand from its
  parent and its siblings.
  **A state that ends with its service** is one whose type implements the library's `Ends` (`stdlib/services/Ends.maxon`),
  `function finish(consumes self)`, which is no message: the service gives it the state once it has stopped, after the
  messages queued before the stop have run (the behaviour a stop queues, `endState` in `maxon-bin/ir/services.maxon`), and, where a
  message whose send took its place before the stop runs after that behaviour, at that message's end, in place of the
  state's drop (the service's ending word, which `rt.service.ending` sets at the spawn,
  is the record's last drop's to call where no behaviour took the state out first). Only a service implements `Ends`: the
  conformance of any other type, to `Ends` or to an interface that extends it, is `E3998` where it is written, since nothing
  would call that `finish`; a value with something to end has a destructor ("Capabilities and destructors"). A bound
  `T implements Ends`, which the state that a service lends meets, an interface that extends `Ends`, and `Ends` written as
  the type of a parameter or a field are no conformance of a type, and are legal; no value goes into one of that type, since
  a state stays with its service (`E3217`). A state that cannot be dropped, one that holds an open
  file, a socket or another value with a destructor, is `E3956` unless its type implements `Ends` (at the declaration of a
  `service`; of a generic one, at the spawn of each instance): the service would drop what only a destructor may end. `maxon fix`
  (kind `ends`) declares the type `Ends`, after the interfaces it implements, and writes its `finish` last in its body, with a
  line that ends each such field where its type has one way to end it that takes nothing (`try self.out.close() otherwise
  ignore`); the body of `finish` ends each field that cannot be dropped, as any `consumes self` must (`E3919`), and what it
  leaves is dropped where it returns, a Reply failing its sender's await then. The interpreter runs the same IR, and a
  service's ending is its record's (`entryServiceEnding`).
  **A message's own handle** is `self.handle`, the `T.handle` of the service whose message runs, the record's word as it is
  (`rt.service.selfHandle`), so a message can pass it to another service that answers by a message of its own
  (`peer.ask(n, back: self.handle)`). It is only in an export or public instance method of the type and in a static factory of
  the type that throws nothing, which runs as the service's first behaviour, so `rt.service.selfHandle` finds the service
  there too (`E3953` elsewhere, a factory that throws among them, which runs where the spawn is: pass the handle as a
  parameter), a type that declares a field named `handle` keeps the name, and the state may keep it, as any handle, since a
  handle keeps nothing alive.
  `self.handle` in a method is the handle of the service that the running code works for, which is
  the state's own ("A service's state" above). Off any service's code, in a method that a throwing factory calls on the state it
  makes, `self.handle` panics.
  **A task watches a stop** with `let done = h.stopped()`, a promise of no value that the service's completion gives: once
  its mailbox is closed, its last message has ended, whichever stop closed it, and every service it ended as their owner has
  completed (`await done`). A watch of a service that has ended already completes at once, and its cancel or
  drop takes it off without waiting. A message never awaits one (`E3221`), as it never awaits a reply. A watch is on the list
  of the service it watches (`serviceWatchesOffset`, "Watching a stop" in `runtime/service.maxon`), so the end of a service
  looks at its own watches alone, a cancel at its one, and a service nobody watches ends having read one word to find so.
  **A posted message** is a message the runtime posts to a service, which no sender awaits: `h.post(m)` makes one, the
  library's `PostedMessage` (`stdlib/services/Posted.maxon`), of `m`, a value of the service's own message union that may carry
  a key (`E3954`), of a kind whose handler returns and throws nothing, since nobody awaits it (`E3955`), and takes nothing that cannot be dropped at the
  instance of the handle, since a posted message that is cancelled or fires after its service has ended is dropped unhandled (`E3968`): a value written as a
  case is that case's, and any other value may be any case, so every one must be. It is linear: a source of posted messages
  takes it, and its `cancel()` drops it unhandled. One queued when a stop drops it runs its unrun body, and one that comes
  behind the service's end is dropped unhandled, on every service. It is a behaviour of the service that no send queued (`postedRecord` and
  `lowerPostedBody` in `maxon-bin/ir/services.maxon`, "Posted messages" in `runtime/service.maxon`): its record is made with no
  acquire (a `when` that gives its record) and holds a hold on the service, its body dispatches on the union's case to the
  case's handler or unrun body, and its start (`rt.service.postedStart`) takes no place in the gate, so it is never slowed,
  and says whether the message runs, is dropped (it was cancelled, or comes behind its service's end) or runs its unrun body
  (a `Discard` stop dropped it). Once its delivery has finished, run or dropped, its
  thunk parks the record on the service in place of its free (`rt.service.postedPark`), and the service's next post takes it
  in place of a new box (`rt.service.postedTake`, "The reused posted record" in `runtime/service.maxon`): a service keeps one
  such record at most, holding nothing and no hold on the service, until a post takes it or the service is freed, so a
  handler that re-arms the notification it was delivered, as a kept connection re-arms its socket's readable, allocates no
  record. A record still queued, armed or running is never reused. Since no source of posted messages can be slowed, a
  kind that the handler of a posted kind sends names a policy (`E3957`, "Fed from outside" under "Backlog policies").
  **A service watches a stop** with `child.notifyStopped(self.handle.post(Sup.Message.childStopped(id)))`: the runtime posts
  the message to its service once the service of `child` has ended, as it would complete a watch, and at once where it has
  ended already. The watch is on the watched service's list and, as an arm is, on the armed list of the service it tells. It is
  not live: the watched service keeps the program alive, not the watch; and a watcher that ends first is told nothing, its watch
  taken off and dropped on it. A message posted to a service that has ended, by an arm or a watch made after its end, is
  dropped too, never handled, so
  nothing runs on an ended service's state, which may be gone. The interpreter runs posted messages, timers and tickers as the runtime does, on its simulated clock (`maxon-bin/dev/interp/posted.maxon`): a
  record is a behaviour that no send queued, a timer a row that holds the record it is armed with or the one of its fire queued and not started,
  and the clock moves to the earliest armed timer when nothing can run; a socket's readiness queues its arm's record as a
  timer's fire does, on the interpreter's loopback (`maxon-bin/dev/interp/socket.maxon`). A reason
  argument, H4's, can come later.
  **A timer posts a message** (`stdlib/services/Timer.maxon`, "Timers that post a message" in `runtime/timers.maxon`):
  `let t = Timer.notifyAfter(5000, message: self.handle.post(Conn.Message.idleTimeout()))` posts the message once, at least
  that many milliseconds (`clock.DurationMs`, at most about 146 years, as a sleep) later, with no green thread waiting for it:
  the timer is a 56-byte record on the timers' heap that holds the posted record. `t.reset(ms)` moves a fire still pending and
  says whether it did (`false` once the timer is spent); `t.rearm(ms, message: m)` arms it anew with another message in any
  state; `t.cancel()` ends it. A cancel, a reset or a rearm drops a fire that is queued and has not started, as Go 1.23's Stop
  and Reset do, so a handler never sees a fire older than the last reset. A fire queued when a stop drops it runs its kind's unrun
  body; a timer that has not fired at the stop is no message, and runs none. A `Timer` is linear, as a `PostedMessage` is
  (`E3919`), so a state that holds one implements `Ends` and its `finish` cancels it; an armed timer is live and keeps its
  service and the program alive, and the end of the service takes the arm back, its message never handled.
  **A ticker posts a message on every tick of a period** (`stdlib/services/Ticker.maxon`, `timerNext` in `runtime/timers.maxon`):
  `let t = Ticker.notifyEvery(10, message: self.handle.post(Poll.Message.tick))` posts its message one period from now, and
  the handler of each tick arms the next with a fresh message, `self.ticker.next(self.handle.post(Poll.Message.tick))`,
  as a socket's readiness is armed anew, so a ticker holds one posted record at a time, as a timer does. The ticks are on a
  grid, the first tick plus a whole number of periods, so they do not drift, and the next tick is worked out when `next` is
  called: the first of the grid past now (`timerGrid`, the last tick plus `late - late mod period` plus a period). A handler
  of a 10 ms ticker that takes 35 ms skips exactly 3 ticks, and its next tick comes on the grid, not at once. Go's
  `time.Ticker` differs: its channel buffers one tick, which a late reader takes at once, then the grid goes on. A ticker
  here has no channel to hold a tick in, and a tick that no handler asked for would be a message the service handles late
  only to learn it is late; the handler that wants to catch up reads the clock. `t.reset(period, message: m)` makes the
  period `period` and arms the ticker on a new grid that starts now, its first tick a period from now, in any state, as a
  timer's rearm does: its armed message and a tick queued and not started are dropped. **A ticker has at most one message
  outstanding, and a reset's message replaces whatever was:** a `next(m)` on a ticker that holds a message already, armed
  or with its tick queued and not started, as it does after a reset in the handler of a tick, drops `m`, never handled, and
  the reset's message is the one handled. A period of 0 ticks at once each time it is armed.
  `t.cancel()` ends it, and a `Ticker` is linear, as a `Timer` is (`E3919`).
  The **error of an await** is the handler's own unless the reply may fail with more: for a message whose policy sheds it
  (`busy`) or of a service whose stop policy may drop a message (`serviceStopped`), the compiler makes an enum, named
  `Worker.work.awaitError`, of the handler's cases, then `busy`, then `serviceStopped` (one the handler already throws
  is the one given), so the words of the handler's cases, and the happy path, are what they were. It is made where the type
  is declared, so a sender in another module reads it with the message, never with a handler's body; a handler on such a kind throws an
  enum, never a union (`E2015`). A program names it as maxon does, `Worker.work.awaitError` or `lib.Worker.work.awaitError`,
  wherever a type is written, and its cases as values (`Worker.work.awaitError.busy`); a generic service's is one enum for every
  instance. A header of the service's module may name it before it is made, as a send error (`PendingMember`): the errors are
  made in passes once the module's policies are declared, each after the error of another message's await its handler throws,
  and a handler whose error would begin with itself through such a chain is `E3091`, naming it, as is one whose chain reaches
  such a cycle, naming the cycle. Every name that no error answers to is `E3011`, with the reason: the type is an interface,
  whose await fails with what its requirement throws; the service declares no such message, its declaration was refused, or
  the function is no message; the message has no reply; its await fails with what its handler throws alone,
  where the reason names that error, or cannot fail, where it throws nothing; or the error was refused where it is declared. A
  typealias of another module that names it is `E2015`, as one that names a send error is. A send to a type that declares nothing, and its await, compile as they
  did, and its messages start by `rt.service.start`; a message of a service whose stop policy is `Discard` starts by `rt.service.stopStart` (or
  `rt.service.shedStart`, which answers the stop too), a load of the gate, whose stopped-at-once flag beside `serviceClosed`
  it reads. The interpreter models both ends, and its oracles count a message dropped at a stop as delivered once, hold
  every reply a sender keeps to one answer and report a service that has not ended as `main` returns; `fuzz --services` stops
  services with replies of a kept and of a shed kind pending.
- **Deferred replies** (`maxon-bin/check/replies.maxon`, `lowerReplyLater` and `lowerReplyAnswer` in `maxon-bin/ir/services.maxon`,
  "Deferred reply" in `runtime/service.maxon`, `stdlib/services/Reply.maxon`), maxon's (`specs/deferred-reply.md`): written as
  the whole initializer of a first-level `let` of a message's body, where no parameter, local, field, constant or type is named
  `reply`, `let pending = reply.later()` takes the message's reply as a
  `Reply with T`, `T` its reply type, which the message parks in its state, a container or a message argument to another
  service, and which some message answers later with `pending.answer(value)`, which consumes it and never waits: a handler that
  needs another service's answer hands it its Reply rather than awaiting (`E3221`). A message that defers declares
  `throws ReplyStopped`, the library's enum, and throws nothing itself; its `return` carries no value. A Reply is never copied
  and is moved like any owned value, so it is answered at most once (`E3102`); its drop unanswered, alone or with what holds it,
  fails its sender's await with `ReplyStopped.serviceStopped`, so every reply a sender keeps is answered once. The deferral is
  read from the declaration (`ast.defers`): the function's header reply and error are what its senders await, in any module,
  while the function itself returns nothing, throws nothing and takes the cell of its reply after its parameters, which its
  behaviour gives it (0 where the sender dropped the reply) instead of answering the cell itself; a send of a message that does
  not defer, and its await, compile as they did. A Reply is that cell, one word, with no box, and a word that is no cell and
  not 0 where the sender dropped the reply, so a union that holds a Reply as its payload's address has 0 for its other case:
  a parked Reply is a word of the state, never a green thread or a timer, its answer is `rt.reply.answer` (where
  `rt.reply.held` says a sender waits, and the
  value is dropped otherwise), and its drop routine calls `rt.reply.drop` (`rt.reply.dropString` for a String, whose await
  takes its words out of a box). A stop of a service whose state can hold a Reply queues a behaviour on its record after the
  queued messages that drops the state, so the
  Replies it holds fail their awaits then, as maxon's do when the service finishes.
  Of a type that implements `Ends` (see "Stops"), the behaviour gives the state to its `finish` instead, and what finish
  leaves, a Reply among it, is dropped where finish returns, so a Reply fails its await after finish has run.
  The gate counts a message from its send's reservation, before its message is queued, so a send that took its place before
  the stop may queue its message after that behaviour; the state is ended, by finish or by its drop, by the service's last
  behaviour, the one whose end finds the service closed with no message counted still to start (`rt.service.stateEnds`):
  that behaviour, or else the end of the last such message.
  That behaviour, like the factory's, is one of the service's own, as a message is: it starts by `rt.service.behaviourStart`,
  which names the service as the one its green thread runs a message of, so its release, the one that leaves the closed
  service with nothing queued, ends it and completes the watches of its stop on whatever green thread it runs, and where
  the type sheds it holds the mark of no policy, which a view walking the queue reads.
  `E3222` refuses, in maxon's words: `reply.later()` in a closure, inside a block, other than as a whole `let` initializer,
  twice, in a message with no reply or with an interface value as its reply, in a generic type, without `throws ReplyStopped`,
  or in what is no message; a deferring message's `return` with a value, its `throw` or propagating `try`, and a call of it
  other than a send; and every way a Reply would leave the service code that holds it: a function whose result can hold one (a
  factory of a service's state aside), wherever the module declares the types it holds one through, an async call of a function
  that takes one, a closure that captures one, and a value that holds one widened to an interface type. `await` of a Reply is `E3005`. The interpreter models a Reply as an object of
  the promise row it answers, whose free fails it, and its oracles hold every reply to one answer; `fuzz --services` parks
  replies of a deferring kind and answers some, so the stops of its graphs drop the others. A deferring message of a
  `service` is checked at its declaration, whether or not a module spawns it, and `reply.later()` in any other function, a method of a
  `type` among them, is `E3222`, since only an export or public instance method of a `service` is a message.
- A handler that returns or throws **replies**: the send gives `Promise with R` (or `Promise with (R, E)`), which the
  sender awaits as an async call's promise (`try await h.total() otherwise 0`, or `let p = try h.total()` and `await p`);
  `_ = try h.total() ...` drops the reply on the service, and a reply sent as a statement is `E3190`, at each send whose value
  the statement may give: the statement's own, a branch of a conditional, an arm of a match, or what a `try` inside covers
  or falls back on, and each that a tuple or the literal of an array or a map among those writes. The `_` of `if let` drops
  a reply as `_ =` does, and beside a branch that gives a promise either is `E3213`. A reply's promise is never tied:
  nothing is lent to a service.
- **Interface handles** (`maxon-bin/check/handles.maxon`, `maxon-bin/ir/handles.maxon`), maxon's (`specs/service-registry.md`):
  `I.handle`, for an interface `I`, is the handle of a service known only by an interface its type implements, so code sends
  to any service that implements `Logger`. A `T.handle` becomes an `I.handle` wherever one is expected (a binding, an
  argument, a return, a field, an element, a message's argument) or by `h as I.handle`; an interface handle becomes no
  other, not even the handle of an interface its own extends (`E3005`, as an interface value does not), and a call through it of a
  requirement of `I` is a send of the service's message of that name (`E3136` for any other name), whose arguments move, which
  fails with what a send of the requirement does, `SendError` or the requirement's own error that holds the arguments
  ("A requirement's send error" above), and whose reply, where the requirement returns or throws, is a promise of what the requirement
  returns and throws. The one who awaits the reply owns it, also where the requirement `returns borrowed`, since a reply moves out of
  the service (`check.crossToService`). The handle of an interface with associated types is at the binding its `with` writes: `Sink.handle with
  Amount` is the handle at `Sink with Amount`, its `with` judged as every written `with` is (`E2055` on an interface that
  declares no `uses`, `E2056` for a count other than its associated types'), a service's handle becomes one only where its type
  implements the interface at that binding (`E3005`), and a send of a requirement that names an associated type takes and
  gives the binding. Through the handle of the bare `Sink`, which reaches a service whatever it binds them to, such a send is
  `E3120`. One send serves every service behind the handle, so each service whose handle becomes an `I.handle`
  declares every requirement as a message of its declaration (`E3136`, also where a method that is not exported meets the
  requirement from an extension, since an extension of a service adds no message), which the conformance holds to the requirement's parameters, reply and
  error, and whose send and await fail with no more than the requirement says (`E3177`): a reply that a `Discard` stop may
  drop needs a requirement whose error has a case `serviceStopped`, as the library's `ReplyStopped` has. A replying message
  with a policy other than `Keep`, a shedding one among them, becomes no interface handle, since its send may be refused
  (`busy`). The
  check is made where the handle becomes an `I.handle`, in the module that sees both, never by a search for the services a
  send may reach. A kind without a reply keeps its policy, and its send through the interface handle runs its type's admit.
  `requestStop()`, `stopped()`, `isStopRequested()`, `mostQueued()`, `notifyStopped(m)` and `clone()` are every handle's, and
  a `requestStop()` through one gives the service behind it its own declared end; `post(m)` is `E3954`, since a posted message is
  a value of the message union of the service's own type. A message that takes a value that cannot be dropped through an
  associated type or `Self`, which the conformance binds, is `E3177`, at the instance of the handle: the requirement it meets has no error of its own, and its
  send would give the arguments back in an error that differs for each service behind the handle ("A message that takes a
  value that cannot be dropped through a binding, behind an `I.handle`" in "Where it differs from Maxon" in
  DIFFERENCES.md). The table of a generic service's instance holds the stubs of that instance, each sending to the message at
  its type arguments (`ir.stubSend`). A posted kind's handler that sends through an `I.handle` is `E3957`: the handle does not name the
  policy of each service behind it. An interface handle is an interface value (see "Interface values in the IR" in COMPILER.md): one word, the
  box of the table of the type's handle as `I.handle` and the type's handle, made where the handle becomes one (in the frame,
  where only lent), so a send allocates nothing. The table's drop and copy entries are the handle's, and its methods are send
  stubs (`ast.sendStub`): for each requirement one that keeps the reply, then those that stop the service, each ending a state
  that can hold a Reply or whose type implements `Ends` as a stop through the type's own handle does, then for each
  requirement with a reply one whose sender discards it. A stub
  is the send through the type's own handle (`sendMessage`), so a send through an interface handle costs one indirect call
  more, and a send through a `T.handle` compiles as it did. Every module that makes a handle an `I.handle` makes the stubs it
  names, and the link keeps one of each, as of an instance. The interpreter runs the same code; `fuzz --services` sends
  every walk with an odd number of hops left through an interface handle.
- **What crosses** is one predicate, `ast.unsendable` (`maxon-bin/ast/crossing.maxon`), for every parameter of a message and of
  the factory, every reply and every error a message throws, at the message of a `service` and at the spawn, and for what a behaviour takes: a scalar, a
  float, a `String`, an enum, a value that owns its parts and holds only what crosses, a `frozen with T` of such a value, a
  handle, an interface value and a function value cross; a borrow, a promise, a state of a service, and anything that holds one do
  not (`E3217`, for a reply's value too, as maxon's, and `E3140` for an error a message throws that cannot cross back). A function value crosses as a frozen value does: its closure owns what it
  captured and only reads it, or has one owner where it changes it, its count is atomic, and a closure that borrows never
  escapes (`E3925`) nor owns what holds a promise (`E3141`). A service still refuses one, as maxon does (`E3217`,
  `ast.unsendableToService`): a message could call it only by waiting on what the check cannot see (`E3221`). An interface
  value may bring one to a service in its box, which then owns all that the function value holds, since code puts none there
  that it is only lent ("A lent function value does not outlive its call"). A
  parameter is `let` or `consumes`, never `mutates` (`E3217`); either way its argument moves into the service,
  so the sender's variable is spent (`E3102`), and the contents of a frozen value, which are lent, are not sent (`E3217`).
  The state holds no promise (`E3216`).
- A message is as visible as its service and no more (`E3167`), as maxon holds it: an unexported type that its module
  spawns may name unexported types in its messages. A spawn in another module does not narrow them.
- An idle service holds its state, its record's words and its gate (48 bytes), and no green thread or stack: each message is a
  behaviour whose record, once it is runnable, is an entry of a run queue, and which takes a green thread's record and a
  stack from its processor's pools only when a processor starts it, and gives them back when it ends, so a handler that
  sleeps or awaits holds one of each for that long and a burst of runnable messages holds their records alone. Measured
  with 100,000 and 1,000,000 idle services spawned in a burst: about 95 bytes each on Windows (private bytes) and 93 on
  Linux (RssAnon) with every core; with one processor, where the spawner runs the whole burst before any factory, about
  180 bytes on Windows, the factories' records freed into the heap's classes, which keeps freed slots for reuse. maxon runs
  a service's messages on one runner, up to 64 a turn; here each is its own behaviour on the one service.
- **Holders never wait** (`E3221`): a message or a factory of a `service` the module declares that keeps a reply, starts a
  service whose factory throws, calls through a function value or an interface, whose target the check cannot see (an
  interface that requires service excepted), or calls a function that may do one of these, is refused, so services never wait
  for each other's replies in a cycle. A wait for a file's lock is not refused, since no check knows which file a path names:
  services that wait for each other's locks park (`runtime/filelocks.maxon`), and the running program reports the deadlock
  once nothing in it can run. On a file system that the runtime does not know to give each file an identity of its own, the waits are in the system
  and nothing is reported ("A wait for a file's lock" in COMPILER.md). The error says
  what waits and names the function that does where the holder only calls it. Where
  what it cannot see is a call through an interface that the program declares, the error names the interface and `fix` declares it
  `requires service` after its `extends` and `where` clauses (`check.requiresServiceFix`), which holds its conformers' methods to a
  message's rules in their place (the bullet "An interface that requires service"). A function of
  another module is judged by what its module's check published (`ast.CallFacts.partyWaits`), one that published nothing as one
  that may; a `service` is held to the rule at its declaration, in its own module. **A function value passed as an argument is judged where it is written**, with no marker on
  function types: the check of a function records which of its function-valued parameters it calls, by its body or by
  passing them to a call that does, and publishes them (`ast.CallFacts.paramCalls`) beside its `partyWaits`, which leaves those
  calls out. At a call of it, a closure written as the argument is checked as code of the caller, which it is, a function
  named there is one the caller calls, a parameter of the caller is one the caller calls in turn, and a function value of
  any other origin (a field, a variable, a call's result) is one the check cannot see, which may wait on another party. So
  `sort`, `sortBy`, `map` and `filter` with a closure are a message's to call, and `sortBy(self.order)` is `E3221`. A
  call through a bound of a type parameter passes its arguments as any call does: which of them it calls is the type
  argument's method's to say, judged at each instance, whichever modules the program is split into. A value whose type is a type
  parameter `G` is judged so too: at an instance whose `G` is a function type it is a function value, which the method it is
  handed to may call, and at any other it is none. So a function publishes the
  parameters that it hands to such a method (`ast.CallFacts.paramGivens`), and, among its calls through bounds, the methods that it
  hands a value whose origin the check cannot see (`ast.BoundRole.given`), as one that a generic takes out of a union, a field or a
  list is, whatever its caller put there. A recursion that passes a function-valued parameter on is taken to call it, at every
  instance; one that passes on a value of the type `G` calls it only where a method it hands it to does. A
  function judged on its own, as a message is, that calls a function value it is given, or hands it to a method of a type parameter,
  calls what the check cannot see.
  **A call of a generic is judged at the type arguments it gives**, each instance apart: a call through a bound of a type
  parameter (`key.hash()`) is a call of the type argument's method, so a message that calls `pick with Calm` and
  `pick with Busy` is refused for the second where `Busy`'s method waits on another party, and one that stays a type
  parameter is a call the check cannot see. The check follows the body of a generic once all the same, at its own type
  parameters: what it finds of it is what the generic may wait for whatever they are, and the calls that it and all it calls
  make through their bounds, which each call of it resolves at the type arguments it gives, one of another module and one in a
  cycle of calls alike (`check/publication.maxon`). The method is the one that the type's conformance gives, for a frozen value that of
  what it holds. One walk of what each function runs gives both this verdict, which stops at
  the first call the check cannot see, and the sends of kinds with no policy that it reaches, in full ("Fed from outside");
  a send of a kind that names a policy may wait for the policy's admit, on no other party, and adds nothing to the walk.
  **Stored code runs at its reader**: the default of a parameter that a call, a send or a spawn leaves out, the default of a
  field that a record literal leaves out, the value of a constant, and the raw value of a case that is a record or a
  function (one laid out in the data section runs nothing), run where the code that reads them does (the last two are built at
  each read), so the walk follows each from its reader as it follows a call (`ast.storedCodeAt` says which
  each site runs). A read that names its case, `Kinds.one.rawValue` or a field read off `Kinds.one`, runs that case's raw
  value alone; a read through any other value runs any case's. Each is judged once where it is declared, with its type parameters bound at the reader; that of
  another module by what its module published (`ast.CallFacts.storedPartyWaits`). A parameter's default that is a function
  value is also the argument a call that leaves it out passes, judged as one written there, once where it is declared: a
  function it names is one the reader calls, a closure is code of the reader, and any other value (a call's result, a
  constant) is one the check cannot see, given to the parameter of the function whose default it is, which may call it. A
  message that leaves out an argument whose default awaits a reply, or names a function that does, or reads a constant or a
  raw value that calls what does, is `E3221`, and a first hop that reaches that way a send of a kind with no policy is
  `E3957`. Stored code that is built inside itself, through raw values as through defaults and constants, is `E2012`.
- **In the IR** a spawn is `rt.service.new` (a record of the service table that holds the state, with the mailbox's gate
  after the record's words) and, for a factory that cannot throw, a `when` on it whose body calls the factory and stores the state. A send
  reads the handle, lowers the arguments as a `consumes` call's, takes a place in the mailbox (`rt.service.reserve`, which
  fails as a call fails, dropping the arguments in flight), makes the reply's cell where the sender keeps one
  (`rt.reply.new`, given the service's record and the address of the behaviour's body) and queues a `when` on the service's record whose body (`<f>$when<n>`, made in `ir/services.maxon`) gives
  the place back (`rt.service.start`), calls the handler with the state and the arguments, drops what a `let` parameter
  only borrowed, and gives the cell what the handler returned and threw (`rt.reply.give`), or drops it. The cell is a
  green thread's record that never runs, so `rt.async.await` awaits it as a coroutine. A behaviour's thunk ends with
  `rt.behaviour.release`, which hands the service on or keeps it while the behaviour is muted; then the runtime runs the
  thunk's finish (`finish run <body>`) once the behaviour is unmuted, which hands the service on through
  `rt.behaviour.resumed` and drops the hold and the record as the thunk would have.
- The interpreter runs services as the runtime does: a service is a record with its gate, each message a behaviour on it
  whose thread may sleep or await while it holds the service, and a reply a promise that the message's behaviour finishes. Its
  handle is the record itself, and the service's generation steps once at its end, after which a send through it fails as
  one to a stopped service (`stale` in `maxon-bin/dev/interp/strands.maxon`).
- Not yet: see "Where it differs from Maxon" in DIFFERENCES.md.

### Source text

A source file is UTF-8, by Zig's rules and two more, each refused where it is:

- Its bytes are well-formed UTF-8: no overlong form, surrogate, code point above U+10FFFF or broken sequence (`E1004`).
  No escape writes a surrogate either: `"\uD800"` is `E1004`, as in maxon, and `�` is the placeholder.
- It holds no control character (U+0000 to U+001F, U+007F) but a tab, a newline, and a carriage return directly before
  a newline, so a file may use CRLF line endings (a lone carriage return is `E1900`).
- It holds none of the Unicode line terminators NEL (U+0085), LS (U+2028) and PS (U+2029) (`E1901`).
- A name, and everything outside comments and string literals, is ASCII: a non-ASCII character there is `E1010`, as is
  each of `?;|&$%~^` and the backtick, which start no token of maxon's either; another ASCII character that starts no
  token here, as a backslash, is one that maxon lexes and its parser refuses, so it is `E2001`.
- It holds no bidirectional control (U+202A to U+202E, U+2066 to U+2069), not even in a comment or a literal, where it
  could make the code read otherwise than it compiles (`E1902`).

A file may start with a UTF-8 byte order mark: its code starts after it, as after a shebang line. A U+FEFF anywhere else
is a stray character (`E1010`).

A file that the compile is asked to read, the path it is given or a source file of the project, that does not exist or cannot
be read holds no source to refuse, so it is refused as an input, at line 1, column 1 (`E1904`): name a file that exists
and that the compiler may read.

A literal or a token that the source leaves unfinished is refused as maxon refuses it: a string literal, or an
interpolation in one, that its line or the file ends (`E1002`, at the quote, or at the brace of the interpolation), and
an interpolation whose brace a quote follows on its line, which was meant as text and is written `\{` (`E1006`, at the
brace); a block comment that the file ends (`E1007`); and a `#` that starts no directive, as a shebang line anywhere but
at the start of the file (`E1009`). A file whose first two bytes are `#!` starts with maxon's shebang line, which the lexer
passes over up to its newline, so the lines below keep their numbers (`syntax.afterShebang`).

A literal writes a character it may not hold as an escape (`"\u001b"`, `b"\x85"`). The rules apply in comments and
literals as in code, so the lexer checks every character, but a correct file pays nothing measurable: printable ASCII
and the tab pass on a range check, in code the DFA stops at any other byte, and only then does `syntax.textCharacter`
decode the character and decide (`maxon-bin/syntax/encoding.maxon`). Each rule is a set of bytes or of byte sequences, which
a vector lexer can test as they are.

### Layout

Layout is what `fmt` writes; the compiler requires only indentation, one statement per line (a line break inside
brackets is no line end), labels, directives at the start of their line, the blank line after clauses that
stand below their declaration, and the encoding rules. A code line indented with a space, or more than one tab deeper
than the line above, is `E2001`; a second statement on a line, a directive that does not start its line, a directive
branch that is not indented are the parser's generic `E2010`. `check`, `build` and
the language server report no other layout diagnostic: they accept several spaces or a tab between tokens, trailing
whitespace, more blank lines anywhere, CRLF line endings, a missing final newline, and comments indented as they like.

`maxon fmt` writes the normal form:

- A line is indented with tabs, one per level, and a body is one level deeper than the line that opens it. A
  blank line holds nothing, not even tabs.
- Tokens on a line are separated by exactly one space, or by none: after `(` and `{`, before `)`, `}`, `,` and
  `:`, around `.` and `[`, before `]`, before the `(` of a call, a declaration's parameters or `int(...)`, and after a unary `-`.
  There is no trailing whitespace, no tab inside a line, and the line ends are LF.
- A line break inside `(`, `[` or `{` is whitespace, and `fmt` writes what the brackets hold on one line: the lexer counts
  one depth over the three, and the next line's indentation is none. A line break joins only inside brackets that close
  later in the file: after one that never closes, the line ends there, as if the bracket were not there, so the parser
  refuses that line and reads the declarations after it. The line of a `#if` or `#elseif` never joins the next, so a
  condition with a bracket left open is the directive's to refuse. A `match` or a block handler (`otherwise 'label'`,
  `otherwise (e) 'label'`) written inside brackets keeps its lines: the first break at the depth of a `match` or of a handler's
  label (the one straight after `otherwise` or `otherwise (e)`; neither `match` nor `otherwise` after a `.` or before a `:`), where
  a label ends the line, ends a line as any line ends, and the lines that follow are indented as a block's are, one tab deeper than the code line the statement starts
  on, until the line of its closing `end`, which stands at that indentation and goes on in the brackets (`f(match a 'm'`,
  the arms, `end 'm', 2)`); `fmt` writes the header, the arms and the `end` on lines of their own, and what follows
  the `end` on its line.
- A comment is a `//` comment: on its own line, indented like the line after it, or after code, separated from
  it by one space. A `/* */` comment is whitespace to the compiler, wherever it stands, and a block comment inside an
  interpolation is accepted; one that the file ends is `E1007`. `fmt` writes a block comment as `//` lines (one for each of its lines,
  trimmed, a leading `*` dropped, an empty one `//`); a comment taken out from between two tokens of a line, from a
  joined break, from an interpolation or from after a directive's words goes after that line, one `//` comment for all
  of them in the order of the text, and one before the code of its line goes on the line above, as does one between the
  `export`, `public` and `static` that open the line.
- A header ends with its clauses: a `has` clause (a service's stop policy, a message's backlog policy, a parallel loop's
  workers, a foreign type's library, a foreign function's symbol) and then any `requires` clauses (a function's, an interface requirement's, a
  `while`'s). The lexer makes no `Newline` and no `Indent` for a line that begins with `requires`, or with `has` and a
  name, so it continues the line before it: a clause is the same tokens on its declaration's line and on a line of its own one tab deeper (a continuing
  line deeper than that is `E2001`, and one no deeper than its declaration is the parser's generic `E2010`), and a
  declaration may use both. `fmt` writes the clauses on the declaration's line where that line is at most 120 columns:
  its indentation (a tab as four), the declaration, every clause and a loop's label, a comment at its end not counted. Else it writes each clause on a line of its own, a loop's label after the last. It decides
  nothing else by width: a declaration broken inside brackets is joined first, and one too long without its clauses
  stays one line. A comment on a line of its own between clauses keeps the declaration broken. Where clauses stand
  below, exactly one blank line follows the last, before the body or an interface's next member, and none before `end`,
  with none between the clauses; the compiler requires that line.
- Exactly one blank line separates two top-level declarations, and a comment block after the last one. Inside a
  type, an enum or a union, exactly one blank line comes before each function (a method or a static function), unless
  it is the first line of the body; a comment above the function goes after the blank line. Where a blank line comes
  before a declaration or a function, and at the start of a file, the comment lines above it may be split into
  paragraphs by one blank line each, and set apart from it by one more. An interface lists its
  functions, one signature per line, as a foreign type does its foreign functions, with no blank lines between them but one
  before and one after a function whose clauses stand below it, none at the start or end of the body. The CPU-level marker `__Raw.avx2Level()` is
  a body's first statement like any other: the blank line after clauses that stand below comes before it. There are no
  other blank lines: none between
  fields or cases, none elsewhere inside a function, none at the start or end of a file. A file ends with one newline and
  starts with no byte order mark. A file of nothing but blank lines and comments declares nothing, so a program of it is
  judged on what it lacks (`E3001`), and `fmt` still writes such a file in the normal form.

The grammar says where `Indent` and `Dedent` go and which tokens join (`-> noSpaceBefore` on a token, `^'('` at a call).
The parser decides the layout, so the parser formats, and a change to a layout rule is "change the rule, run `fmt`":
`Parser.gapBefore` says what separates a token from the one before it (none, one space, a line start or the end of a
line), the `BlankRule` of the line and its `lineFault` and `endFault` say which blank lines come before a line, and
`directiveTabs` gives the indentation of a directive's lines. The formatting parser writes them in `Formatter`: the output is the token
stream with those gaps, a tab per `Indent`, and the comments, which the lexer skips but which stay in the gaps of the
source. A comment on its own line is written indented like the line after it, a comment after code one space after it, and
the text of a comment is never changed. Blank lines between comment paragraphs stay where a blank line is allowed, and go
where it is not. An interpolation is formatted by the same parser, in its own pass.

`fmt` reads any source that parses: line endings are first made LF, a byte order mark is dropped and a missing final newline
is added, and the gaps and blank lines are then written as above. A file that does not parse is left alone. `fmt` proves its
output by idempotence (formatting the output again changes nothing) and by token equality with the input, as gofmt is tested,
so a formatter bug never changes a program.

### Default parameter values, static fields, default throws and fallthrough

A parameter takes a default with `= expr` after its type (`function connect(port Port = 80, retries Retries = 3)`), on any
parameter that is not `mutates`, and on a function or a method but not on an interface requirement, a union case or a
closure (`E2015`, which names the parameter and says to remove the default and pass the place at each call; the call that leaves the argument out is not refused again for it). The default is an expression of the module that declares the function, written and resolved there without the
parameters, and a call that leaves the argument out evaluates it, in that module, as an argument of its own (a default naming a
constant, an enum case or a `static let` reads it there). What the default makes lives as long as an argument written
there would (`check.passedLenders`): its statement ends it, so what the call borrows of it, or lends of it where the
callee may return a place in it (see "Ownership"), outlives the statement (bound, returned, kept in a field, borrowed by
an error that a handler names) only where a
binding keeps it, as it keeps a value reached through the fallback of a lent try, and is `E3927` or
`E3926` otherwise. A binding keeps of a default only what its value lies in or borrows, as of an argument written there,
through the defaults that the default leaves out in turn, and the statement ends the rest (`ast.DefaultKeeps`). A default
that lies in the executable's data lasts, which is the one way an argument left out is judged otherwise than the value
written there: a constant of the data written as the argument is no place of the function's caller, `E3926` where it is
returned borrowed. The module that declares the default judges it
(`ast.DefaultLends`), a field's too, which a record literal leaves out. The coroutine of an `async` call that its statement does not
await, a message and the factory of a service own the default they are given for a `let` parameter: the value it makes, or a copy of
the place it lends. Where the type has no copy, a message and a factory are refused at the call (`E3901`, `check.requireGivenDefault`),
and a coroutine reads the place, owning the temporaries of the default that it lies in. It is typed against the parameter's type where
the function is checked (ownership and ranges too, as the argument of a call), so one that makes a value which cannot be
dropped, the owner of a service or what holds one among them, is `E3919` (a promise `E3213`) unless its parameter is
`consumes`, and so is one that leaves such a value within what it computes, a field's too (`check.checkHeldValue`). The call keeps `0` in
`CallInfo.ordered` for it, which lowering fills from `ParamSpec.defaultExpr`. What it may wait for and send is the
reader's, and a default that is a function value is the
argument the call passes (see "Services", stored code). A call may leave out any parameter that has a default; the first argument may be named when the
first parameter has a default (`connect(retries: 5)`), a later argument is always named, and a missing parameter with no default
is `E3036` as before, which counts the arguments the author writes and names the range from the parameters with no default to all of them (`'connect' expects 0 to 2 argument(s) but 3 were provided`).

A call computes the arguments it writes in the order it writes them, and then the defaults it leaves out in the order of the
parameters, but a lazy parameter's argument or default runs where the callee reads it. The fields of a record literal, the
payloads of a case and the arguments of a built-in likewise: `ast.evaluationOrder` gives their order, and `ast.collectionParts`
that of a map literal's keys and values, to lowering and to each check that follows what a program does. `ir.orderedArgs`
computes a call's arguments and lists their registers in parameter order. A built-in row with `first=place` takes
the address of its first argument. With `first=text`, the handler reads the string literal from the call itself,
so the register list starts with the next argument. The target of an assignment is computed before its value.

A default that is the plain name `__line__` or `__file__` alone is the position of the call that leaves the argument out, as
maxon's is (`specs/source-location-defaults.md`): the line of the name the call calls (`Tree.reportStartOf` of the call, so a
method's name after the last `.`), and the path of the file that holds it below the project's root, `/`-separated on every host
(a root file is its name, a file of a module is its module's directory and its name; a file of the library is named below the
library's root). The parameters are declared `SourceLineNumber`, the built-in alias `int(1 to i32.max)`, and `String`. They are
ordinary identifiers, not keywords: `ParamSpec.callerLocation` records which one a default is when the function is declared, a
call lowers the default as a constant (`ir.lowerDefault`: an integer or a string literal, no cost in the callee, and the position
is the caller's whichever module the function is in), and a call that writes the argument out uses it, which is how a function
hands on the position it was given. A line a parameter's type does not hold is refused at the call (`E3005`, as a written
argument would be) by `checkCallerLine`, which a type that holds every line never asks. Anywhere else the name is `E2060`: in
another expression, in a field's default, as part of a larger default (`__line__ + 1`) and in a declaration of the library tier,
which may declare other `__` names.

`default throws E` in a match, as a statement or an expression, is the statement `throw E` as the whole of an arm (the parser builds a
`ThrowStmt` for it), so the function must declare `throws` and an arm of an expression has no value. Because the arm is a
`throw` statement, `default then throw E` is accepted for the `default` of a match on an enum or a union as well, where maxon says
`E2046`.

`stmt and fallthrough` ends the arm of a match statement: after it the next arm's statement runs without testing that arm's
pattern, and on the last arm it leaves the match. `and` followed by `fallthrough` is not an operator (the `and` of an
expression carries a guard in the grammar, `{notFallthrough}?`), `fallthrough` is a reserved word, and `return ... and
fallthrough` is `E2025`. The arm it falls into must bind no payload name (`E2015`): the ownership and range analyses join the
state the arm leaves with the one the dispatch gives the next arm, and lowering jumps to the body of the next arm. `E2025` is
reported at the arm's statement and not at the `and`, and `and fallthrough` after a `gives` arm is a syntax error.

`static let name = expr` in the body of a type, an enum or a union, or in an extension of one (see "Extensions"), declares a
constant of the type, read as `Type.name` anywhere and as `name` inside the type's own body or the extension, where its
initializer is also written (it may build `Self{...}`, which a constant of the module may not). The
parser makes it a constant of the module named `Type.name`, as it does a `typealias` of a type's body, and the resolver turns
`Type.name` into a name bound to it, so it is typed, ranged, ordered (`E2012` for a cycle) and lowered as a module-level `let`:
its value is read from the data section when it is a box known before the program runs and inlined at each use otherwise
(see "Constants in the data section" in COMPILER.md), and a call in its initializer is `E3220` unless it is a literal factory (see "Raw
values"), which the initializer may call by its bare name as one of the type's methods may, `create` of an `Array` or a
`FixedArray`, or a case of a union (see "Constants in the data section" in COMPILER.md). The type such a call is made on
is judged as the type, however it is written: by its name, by a typealias, or as `Owner.member`, a typealias of a type,
of an instance's alias or one an extension adds, and a message union (`Api.Message.put(3)`). A `match` whose value is a
number, an enum or a bool is `E2045` in the initializer of a static let or of a module-level `let`, as in maxon: such a constant is folded before
the program runs, and a match is not. One that an extension adds is filed, as its typealiases are, under the type it extends in the module that writes the
extension (`ast.ExtAlias`), and found as its methods are, where the module sees the extension: the check makes `Type.name` a
name bound to it (`readTypeStatic`), as it does one of the type's body written after a typealias of the type. In the
initializer of a constant, which the constants stage types on a tree it shares, the read is typed there and made a name by
the bodies stage (`Checker.deferredNames`), and the constants stage orders the constant after the static it reads
(`staticReadBy`).

A static let of a generic type whose value names the type's parameters or `Self` (`static let width = sizeof(T)`,
`static let origin = Self{size: 0}`), through an expression whose type names them too (`Me{}`, where `Me` is a typealias of
the type at its own parameters), asks about one by an instance constant of the library (`__Builtins.elementsAreBoxed()`), or
reads such a static, is one for each instance of the type (`ConstValue.instancing`).
A closure's body counts, a static call on such a typealias (`Me.name()`) or of a static function of the type by its bare
name included, whether or not the function reads a parameter. Such a static is
read through an instance, a typealias of one (`typealias CountBox = Box with Count`, `CountBox.width`), which binds the
parameters, or by its bare name in the type's own methods, whose instance binds them; through the generic type's own name
nothing says which instance, and it is `E2056`, saying to read it through one. The check records the instance at the read
(`Typing.staticInstances`) and types the read with the parameters bound; lowering builds the value where it is read with
them bound (`valueIn`), and finding instances follows the read to the calls of the value with them bound
(`ir.visitStored`), so an instance never read is never built, and the value is never laid out in the data section. Any
other static let of a generic type is one value, read through the type itself (`Box.limit`); read through an instance or a
typealias of one it is maxon's `E2073`. A `static var` is not supported.

**A constant's size.** A constant is laid out whole in the executable's data, so a top-level or `static let`, a case's raw
value and a field's default may lay out at most 16777216 bytes (2^24) there. A larger one is `E3227`, which names the bytes:
build the value in a function that returns it. Every byte that the value adds counts: each array's header and elements, the
room of `create(n, zeroed: false)`, each String's text, and each copy, so a constant named inside another counts again there
and `FixedArray.create(value:)` counts the value once for each element. A value built where it is read, the same `create`
in a function's body among them, has no such limit. The default of a generic type's field in whose value a type
parameter takes part is judged at the type arguments of each constant and each other default that takes it, and refused there,
not where it is declared: one that none of them takes is not refused.

### Lazy parameters

`lazy` before a parameter's name, in place of a convention, makes the parameter lazy: `function debug(lazy message String)`.
The word is contextual (`ast.lazyWord`, the parser's `atLazy`): it is `lazy` only before a name and a type, so a parameter, a
function or a local may still be named `lazy`. The argument of a lazy parameter is an expression of the caller that runs
only where the callee reads the parameter, so `log.debug("x = {expensive()}")` costs a disabled logger the compare of its
level and a branch: nothing of the argument is evaluated, allocated or boxed. A default of a lazy parameter is lazy too.

- **At the call** the argument may only read the caller's places, which it lends until the call ends. It moves none,
  consumes none, passes none to a `mutates` parameter, directly or through a place that a method lends, calls no
  function value of the caller's that `mutates captures`, and no other argument of the same call, nor its receiver,
  changes or takes a place it reads, a part of one or what holds one, itself or anywhere nested in it: a call, a branch, a
  fallback, a closure it makes, or a change through a lend (`E3983`, whose fix binds the value with `let` before the
  call). It is so whatever the callee does with the parameter and in whichever order the arguments are written, but for a
  take written first, which leaves the lazy one a use of a moved value (`E3102`), and a constant, which is copied where it
  is taken. A change on a path that leaves before the call is none. The argument holds no `try`, `await` or closure
  (`E3984`). Its temporaries are its own.
- **In the callee** a read gives what the argument gives, lent as a `let` parameter's value is, so `log.info(message)` with a
  `String` local copies nothing: a place of the caller as it stands, or a value the argument made, which lives until the
  statement that reads it ends. The callee cannot tell which, so nothing that borrows what a read gives outlives that
  statement (`check.endsWithRead`): the value itself is bound by no `let` (`E3900`), and what a call lends of it
  (`let k = lend(v)`, `let k = try v.get(0) otherwise ...`), a value that holds a borrow of it (a view, a cursor, a record
  or a tuple of one) and a closure that captured it are bound by none (`E3927`), nor does a handler name an error that borrows it.
  A read in a branch of a conditional, an arm of a match, a side of a `try` that gives a value or the argument of another
  lazy parameter ends there, so what those give borrows none of it. The message says to read the parameter where its value
  is needed, or to copy it. The statement that reads it may borrow it however deep: a `for` over it or over a view of it, a
  `match` of it with what its arms bind, a closure passed to a call. What borrows none of it is bound as any value is: a clone,
  a number, a text made of it, and what is made of a view that it gives, which borrows only what that view does. A read is a
  move to the check of moves: at most one read on every path, and a second is `E3985`, whose fix reads it once into a copy,
  `let m = message.clone()`. Passing the parameter on to another lazy parameter is its read and runs nothing until that
  callee reads it. A parameter that the callee reads on several paths has the argument's code in each of its calls once for
  each of those reads, as if the program had written it on each.
- **In an async call** the coroutine makes the argument itself, where the function reads the parameter, so `async
  log.info("x = {n}")` evaluates nothing of the argument at the start, and nothing at all where the logger refuses the level or
  the promise is cancelled first. What the argument reads of the caller is taken at the start: a number, in a local, a parameter or a
  capture, is copied, so the argument gives the value of the start and the caller may change it while the promise is pending;
  what holds memory is lent to be read until the await, as an argument of a `let` parameter is: a String, a record and each
  field of it, a number in one among them, a collection and an element of it, a view, an interface value, `self`. So a change or
  a move of it before the await is `E3943`, and the promise is tied to it (`E3212`). The rules of the call without `async` hold
  too, and a value bound to its green thread (`E3217`) or one that can hold a `Reply` (`E3222`) is refused where the argument reads
  it. Where the statement awaits or cancels the promise at once, nothing is lent past it. The argument of a lazy parameter of
  an async call may not read a lazy parameter of the function that makes the call (`E3984`): that one's argument is its
  caller's, who made a direct call and may read there a value bound to its green thread, which no coroutine may. Make the
  value first, `let m = message.clone()`, and pass `m`; put both under the condition that needs the value, such as
  `if log.enabled(level)`, and it is still made only there. The clone runs the argument in this function, before the call
  starts; to have it run where the callee reads it, take a function value in place of the lazy parameter, `typealias Make =
  function() returns String` and a parameter `message Make`, and pass `message()`: the caller writes the closure, which is
  held to what a closure may capture. The call without `async` passes the parameter on as it is. Any
  other parameter may be given what a lazy parameter gives, `let p = async show(message)`: that value is made at the start,
  is lent until the await as any place is, and ends with the block that the call stands in, not with the statement. So what the
  await gives may hold a borrow of it in that block (`let p = async cut(v)`, `let k = await p`), and an error of the call is
  named only by a handler in it. That goes for the arguments of the call alone: the promise of a call that lends a place in it
  (`let p = async lend(v)`), and a closure that captured the parameter and is given to a coroutine that the statement does not
  await, are `E3927`.
- **What a lazy argument gives.** A place that a lazy argument lends may lie in a value that the argument makes, which ends with the
  statement that reads the parameter, as the place that a `try` lends on a success may lie in one that ends with its
  statement. An argument that holds a borrow of what it makes is `E3927`, as the value of a branch is. A function may return, or store in
  a `mutates` parameter, a value that holds a borrow of its lazy parameter, for a caller that gives it a place that lives on. A
  call that gives it a value the argument makes, or its own lazy parameter, is `E3927` where its result holds a borrow that may be
  of that value: the value has ended when the caller gets the result.
- **Always copied.** A function with a lazy parameter is an expanded function (see "Expanded functions"): it is copied
  into each of its calls, across modules too, and has no code of its own in the image. No borrowed result is lent from a
  lazy parameter, nor does a precondition read one (`E3986`). Operators may take one. A generic one is copied as the
  instance its call needs.
- **Lowering** (`ir/lazy.maxon`, `opt/expanded.maxon`). A call passes for a lazy parameter a `LazyArg` of a region of the
  caller's blocks that nothing enters (`ir.LazyRegion`): the argument's code, ending in the value, and the release of what it
  made. The callee reads the parameter with `LazyRead` and releases it with `LazyRelease` where the statement's temporaries
  end. A module lowers, beside its code, each function with a lazy parameter that its code calls, whichever module declares
  it (`InstanceSet.expanded`, found as instances are), and where its lower ends, before anything reads its functions, the
  expansion copies each callee's body into each call, as the inliner copies a body. The first read of a parameter jumps
  into the region and every other read into a copy of it, each release likewise, so an argument read on several paths is in
  the code once for each; a region and a release are each entered from one place, and their ends jump back to it. A region
  no read reaches is dropped with the blocks nothing reaches, so an argument the callee does not read costs nothing; a
  `LazyArg`, `LazyRead` or `LazyRelease` that reaches a later pass, the interpreter or the back end is an internal error. The
  interpreter runs the expanded IR. In an async call the region is code of the start body (see "Coroutines: async and
  await"), which has the slots of the function around it, as a parallel loop's chunk has; what the region reads of them crosses as
  the body's last parameters (`ir/startreads.maxon`). The body of such a function crosses modules as its source does, as a generic's does: a
  module's public text keeps it (`ast.Surface`), so an edit of it rebuilds the modules that call it and no others. A
  function with a lazy parameter that nothing calls is never lowered, so an error that only lowering finds in its body is
  reported only once something calls it, as a generic's is only once it has an instance. It is at its place in the body,
  and one error however many calls and modules copy the function, or one for each instance that the message names apart.

### Expanded functions

A function is copied into each of its calls, and has no code of its own in the image, when it has a lazy parameter or
when it takes the runtime's vector (`__Vector128`, `__Vector256`) as a parameter or gives one as its result. One predicate
decides it (`ast.expandedBy`, whose `ast.Expansion` names the reason), and the checks, the instances, the lowering and the
expansion all ask it. Nothing marks such a function: its signature is the reason.

- **Refused uses.** An expanded function is called directly and nothing else: it is no function value and is passed to no
  function-typed parameter, has no address of its code (`__Raw.codeAddress`) and is no message of a service (`E3986`); an async
  call starts one, whose copy is in the start body, where a vector crosses as its 64-bit lanes, unless it gives a vector, which no
  promise holds (`E3986`), or is lent one to change, whose lanes the coroutine has no place to write back to (`E3965`); no requirement of an interface, nor a method that meets one, is one (`E3988`); and one that
  reaches itself through calls of expanded functions is `E3987`, found where the module that calls it finds its instances, at the call
  of the cycle that ranks first (see "Generics", Limits).
- **A vector in a signature.** No calling convention passes a vector, so a function with one in its signature exists only
  as its copies, which the expansion makes before anything else reads the caller (`opt/expanded.maxon`): an argument is the
  caller's own register, the result is the copy's, and a `mutates` vector parameter is the caller's local, which the copy
  reads and writes through its address until the optimizer makes it a register again (`opt/slotaddrs.maxon`). A constant
  that a vector intrinsic takes (a lane, a shift, a selection) is still a literal or a named constant in the body, so a
  choice among several is an `if` on a parameter that the caller passes as a constant, which the fold decides in each copy.
  A vector is still no field, payload, element, type argument, or parameter or result of a function type or a closure, is captured by
  no closure and read by no parallel loop's body from the code around it, and has no extension (`E3965`), since a function value is no
  copy and a word of a layout holds half of it.

### The log library

`stdlib/system/log` is this compiler's own (see "Where it differs from Maxon" in DIFFERENCES.md): a program makes its loggers and passes them, and
deciding whether to log is one compare of the logger's own floor with the call's rank. Nothing else runs for a call the logger
refuses, since the message and the attributes are lazy parameters (see "Lazy parameters"), and the level can change at run time.

<!-- within:
typealias Rows = int(0 to 1000)

function count(path FilePath) returns Rows
	return 0 if path.filename() == "" else 1
end 'count'

...
-->
```maxon fragment
function main() returns ExitCode
	let path = FilePath from "rows.csv"
	let log = Logger.console() // text on standard output, from INFO
	log.info("started", attrs: [LogAttr.string("version", value: "1.4")])
	load(log, path: path)
	let audit = try Logger.file(path, level: LogLevel.debug) otherwise return 1
	load(audit, path: path) // the same function, now to the file
	return 0
end 'main'

function load(log Logger, path FilePath)
	log.debug("parsed {count(path)} rows") // nothing of it runs below DEBUG
end 'load'
```

- **Levels** are maxon's: `LogLevel` with its `rank` (`trace` -8, `debug` -4, `info` 0, `warn` 4, `error` 8), `create(rank)`
  named after the standard level at or below it (`INFO+2`, `DEBUG-2`), `named(name, rank:)`, and `LogLevels`, a sink's floor
  with overrides by dotted level group, the most specific winning.
- **A call.** `trace`, `debug`, `info`, `warn`, `error` and `log(level, …)` take `lazy message String`, `lazy attrs LogAttrs`
  and the caller's `__file__` and `__line__`. Each is copied into its call as `if floor <= rank` and one call of the logger's
  `emit`, which is out of line: a refused call loads the floor (from the logger's box where it is a parameter or a local,
  through one more load where it is a field), compares it with the level's rank and branches, with no call, no allocation and
  nothing zeroed in the caller's prologue (`tests/ir/a-disabled-log-call-over-two-sinks-is-one-compare.maxon`). The rank of `LogLevel.debug`, a field of a `static let` laid out as data, is loaded from the data (#444). An admitted call formats its record into the thread's scratch bytes (see "Scratch bytes" in COMPILER.md in "The
  runtime") and writes it to each sink whose own floor admits it, whole, under the sink's lock, before it returns. A record to a
  stream or a file allocates nothing of its own; one that a task logs to a program's own writer is copied and written by a
  service of the library's while the task waits. What the call's arguments make is theirs: an interpolated message allocates its String, an
  attribute array its array and each attribute, a float attribute its digits, and the default of `attrs`, an empty array,
  one allocation where the call is admitted (not yet a frame area). `log.enabled(level)` guards work that only a record
  needs.
- **What a lazy argument may not hold.** A lazy argument holds no `try`, `await` or closure (`E3984`), so the first
  interpolated `try` in a log call is refused, and it moves nothing of the caller's (`E3983`), so a `String` it puts in an
  attribute is copied: `LogAttr.string("path", value: path.clone())`. The two fixes of a `try`: bind the value before the
  call, which runs it whether or not the logger writes,

  <!-- within:
  typealias ByteSize = int(0 to 1000)

  enum SizeError implements Error
  	unknown
  end 'SizeError'

  type Report
  	var bytes as ByteSize

  	function size() returns ByteSize throws SizeError
  		if bytes == 0 then throw SizeError.unknown
  		return bytes
  	end 'size'
  end 'Report'

  function describe(file Report, log Logger)
  	...
  end 'describe'
  -->
  ```maxon fragment
  let size = try file.size() otherwise 0
  log.debug("size {size}")
  ```

  or guard the work by the level, so that it runs only where the logger writes:

  <!-- within:
  typealias ByteSize = int(0 to 1000)

  enum SizeError implements Error
  	unknown
  end 'SizeError'

  type Report
  	var bytes as ByteSize

  	function size() returns ByteSize throws SizeError
  		if bytes == 0 then throw SizeError.unknown
  		return bytes
  	end 'size'
  end 'Report'

  function describe(file Report, log Logger)
  	...
  end 'describe'
  -->
  ```maxon fragment
  if log.enabled(LogLevel.debug) 'size'
  	let size = try file.size() otherwise 0
  	log.debug("size {size}")
  end 'size'
  ```
- **No interface of a program's own.** A function with a lazy parameter meets no requirement (`E3988`), so a program cannot
  put `Logger` behind an interface of its own with lazy methods. It passes the `Logger` itself: every function that takes
  `log Logger` takes a console logger, a file logger or a root's alike.
- **The simple loggers.** `Logger.console(level: = info, stream: = standardOutput, format: = text, options: =
  LogOptions.standard())` writes text (`LogLineFormat.text`) or JSON lines to a standard stream, and `Logger.file(path, level:,
  format:, options:)` appends them to a file, made where it is not there, which throws `FileWriteError` only where the open
  fails. Neither has a root or anything to end: the streams are the process's, and a file of `Logger.file` stays open for the
  life of the process, one descriptor and one lock for every logger of it, however its path is spelled (see "Log sinks" in COMPILER.md).
  Making either allocates the logger and its two frozen parts, its level table and its shape, once; nothing is allocated per
  record. `LogOptions.create(addTime:, addSource:)` says whether a line carries its time (RFC 3339 UTC, to the millisecond in
  text, to the nanosecond in JSON) and its `file:line`.
- **A root.** `LogRoot.create()` is a linear owner of named sinks, each with its own levels: `addConsole(name, stream:,
  level:, format:)`, `addFile(name, path:, level:, format:)` and `addWriter(name, writer:, level:, format:)`, where `format`
  is `LogFormat.text(options)`, `json(options)` or `custom(formatter)`; a name it already has is `LogError.duplicateSink`
  and a file it cannot open `openFailed`. `root.logger(group: = "")` makes a logger of a level group, whose floor is the
  least of its sinks' floors for the group; `setLevel(sink, level:)`, `setGroupLevel(sink, group:, level:)` and
  `clearGroupLevel(sink, group:)` change a sink's levels (`LogError.noSuchSink` for a name it has not got), and
  `dropped(sink)` reads what a sink dropped. `end(destructs self) returns Count throws LogEndError` closes the files it
  opened and gives each custom writer back to its `finish`, and gives how many sinks it ended. It does not end its console
  sinks: the standard streams are the process's and nothing is closed, so a logger of an ended root goes on writing to them,
  and their dropped count stays what the system refused; its writes to the root's files and writers are dropped and counted.
  Every sink is ended even where one fails, and the first failure is thrown (`closeFailed(sink)`).
- **Changing a level.** No word is shared between threads: each logger carries its own copy of its floor, and a change
  reaches it by a new logger or by a message. `log.setLevel(level)` and `withLevel(level)` change one logger's floor (never
  below its group's least, so an admitted call always has a sink). A root's change makes a new frozen `LogLevelTable` and
  sends it to each service that subscribed (`root.subscribe(h)`, a handle of a service that implements `LogLevelListener`,
  whose `setLogLevels(mutates self, levels frozen with LogLevelTable)` hands it to its logger's `applyLevels`); a service
  that has stopped is dropped at the first send it fails. Declare the message `has backlogPolicy Latest`, so only the newest table is
  handled. Code that holds a logger and is given no new one, and a service that did not subscribe, keeps the floor it had.
  A table whose sinks do not begin with the logger's, another root's, is ignored; a logger made before a sink was added does
  not write to that sink.
- **Attributes and groups.** `LogAttr` is `string`, `count`, `int`, `float`, `bool` or `group(name, attrs:)`, written as
  maxon's are: `LogAttr.string("path", value: p)`. `withAttrs(attrs)` binds attributes before every record's own and
  `withGroup(name)` nests every later one under the group (`req.id=7` in text, `"req":{"id":7}` in JSON, opened only where an
  attribute follows): each formats its part once, for each sink, into a new frozen shape, and nothing per record. Level
  groups are the root's (`root.logger(group:)`).
- **The formats** are maxon's: the text line `time=… level=… source=file:line msg=…` and then ` key=value` for each attribute,
  a value quoted with JSON's escapes where it is empty or holds a space, a control byte, a quote, `=` or the delete byte; and
  one JSON object per line, a float that JSON cannot hold written as a string.
- **A program's own format and writer.** `LogFormatter` (`format(record, into:)` and `formatBound(attrs, group:, into:)`)
  and `LogWriter` (`write(mutates self, bytes ByteArray)` and `finish(consumes self)`) require service. A formatter runs on
  whatever thread logs. A writer is moved into its sink (`__LogSink`, see "Log sinks" in COMPILER.md), which calls it under the sink's lock,
  so it keeps its state with no lock of its own. It must be droppable to be an interface value (`E3919`), so an open file is
  no writer: `addFile` is the file sink.
  Its `write` runs in a service's code: in the service that logs, or, for a record that a task logs (`main`, a test, their
  coroutines and loop parts), in a service of the library's for the sink while the task waits. So a send in it does not
  wait, and it may send to a service that logs through the same root. A task waits for its record whether it is cancelled or
  not: a cancel ends no wait of a log call, and no send in `write` is refused for it. On `wasm32-wasi` `write` runs where
  the record is logged.

### The debug stream

`__DebugStream` is maxon's (`specs/debugstream-name-id.md`, `debugstream-log-events.md`): a built-in type of static
functions alone, which any program may call, every argument by its place (a label is `E2067`). `nameId("name")` is the id of a
name, which only a string literal with no hole writes (a value is `E3005` at it, a hole `E2010` at its `{`): the names of the
whole program are numbered from 1, in the output order of its modules ("Output order" in COMPILER.md) and, in each, of the
calls (`ast.ModuleNaming.debugStreamNames`, recorded by the resolve), so a name written twice, in any module, has one id, and the empty name is 0, maxon's id of no name.
The order numbers them (`nameIdsOf`, `maxon-bin/driver/tasks.maxon`), since it is the one task that sees what every module's resolve found, and
gives each module the ids of its own names, which its cache key holds, as another module's names decide them. No check reads an id:
`nameId` is an `int(0 to 65535)`, what the 16-bit field of an event holds, so a place that holds fewer of those is reached with
`try` (`E3057`), and a module's findings do not rest on the names another writes. A compile that makes code types each call as its
id, a constant, once its check is done (`check.giveNameIds`). A program writes at most 65534 names and a name at most 65535 bytes,
which is what the table it carries counts (`E9000`). `enabled()` answers whether a monitor reads the stream, and `phaseBegin(nameId, unitId)`,
`phaseEnd(nameId, unitId)`, `event(nameId, cat, lvl, unitId, a0, a1)` and `text(cat, lvl, unitId, message)` write an event to
it: each argument a word of any integer type but `text`'s message, a borrowed `String` (another kind is `E3005` at the
member), and each a statement of its own, since it gives no value (`E2004`). A build without `--debugstream` is maxon's build
without it: `enabled()` is `false` and the four that write are no code. A build given `--debugstream` (part of the cache's key,
and what `debugstream(true)` holds for, see "Conditional compilation and tests") lowers `enabled()` and the four to
calls of the producer, `runtime/debugstream.maxon` (`rt.ds.enabled`, `rt.ds.phase`, `rt.ds.event`, `rt.ds.text`), which
writes the log family's events into the ring of the shared segment that `MAXON_DEBUGSTREAM` names, in maxon's wire format with
the words of a doorbell added (docs/internals/debug-stream.md): a 128-byte header, a 2 MiB ring and a 64 KiB reserve; an entry reserved under the
ring's lock with its header uncommitted, its payload written, and its committed bit set last with a store that a waiting reader's
look cannot pass; a padding
entry where an entry would cross the ring's end; an event the ring has no room for dropped and counted. The producer attaches on
the first call that asks, where maxon's entry stub attaches before `main` (the scheduler's word `schedDebugStreamOffset`
holds its state): it adopts the segment, checks the magic, announces its schema, checks the monitor's and claims the segment,
so a process the program starts, which inherits the variable, stays dark, and so does a program with no segment, whose
`enabled()` is `false`. A log entry carries the green thread and the processor that wrote it. The names of the program's
`nameId` calls travel in the executable, as maxon's do: the stub's data holds maxon's `MXDS_STRS` table
(`ir.debugStreamNameBlob`), the empty name of id 0 first, which a reader of the stream finds where the entry's first
instruction takes its address, never by its magic alone, since a program's own data may hold those bytes. Under the interpreter the
producer is dark. The log family is written, and the scheduler's by a build given `--async-trace` (`runtime/schedtrace.maxon`, an
entry of each event that the monitor prints as the trace's line, `<event> g=<id> p=<id>`); the memory manager's events are not (see "Where it differs from Maxon" in DIFFERENCES.md: there is no
per-allocation trace).
`maxon monitor [--filter=log|sched|all] <exe> [args...]` is maxon's `maxon monitor` (`maxon-bin/driver/monitor.maxon`, over
the debugger's reader of the stream, which `maxon debug --trace` drains too): it
publishes the segment (`md<space>-<pid>-<serial>`, the library's `segmentName`: the tag of the process's pid space, its id in ten digits and a serial of at most five, 31 bytes at most) and seeds its header, the magic last, before it starts the program with
`MAXON_DEBUGSTREAM` naming it and its standard streams the monitor's own (the ring is marked, so that what a killed
reader leaves is removed: docs/internals/debug-stream.md, "What a ring leaves behind"); while the program runs it waits for the ring's
doorbell and for the program's end, drains the ring's committed entries in order and gives the read cursor back, and prints each log event as maxon's decoder words it, `[+SSSS.mmm] <event>`
on standard output (`log_phase_begin <name> gt=0x<green> P<processor> unit=<unit>`, `log_event <name> cat=.. lvl=.. ...
a0=.. a1=..`, `log_text cat=.. lvl=.. ... <text>`), a name the table lacks as `name=<id>`; once the program has ended it
steps over an entry its producer left uncommitted, counting it abandoned, prints maxon's summary on standard error
(`[debugstream] <n> events, <d> dropped, peak buffer: ...`, nothing for a run that never attached) and exits with the
program's code. What the monitor cannot read is refused, never skipped, with why on standard error and exit code 2: an executable
it cannot read or whose table of names is cut short, before the program starts; a producer of another schema or a ring its wire
format does not allow (an entry shorter than its header or past the write cursor, a log entry shorter than its fields, a negative
count in the header), which stops the draining, once the program has ended. The log family and the scheduler's are decoded; `--filter` names which of them print. The spec runner runs a test that reads the
log family (`<!-- LogTrace -->`, a `log-trace` block) as maxon's capture mode does: built with `--debugstream`, run natively
with a segment of its own that the runner's launch names to the program, and held to its block by maxon's normalization, the log lines alone without their stamp and their
`gt=0x... P..` identity.

### Conditional compilation and tests

`#if condition`, `#elseif condition`, `#else` and `#endif` include or leave out code by the target
(`docs/LANGUAGE_REFERENCE.md`, "Conditional Compilation"). A directive stands on a line of its own, between declarations,
between the statements of a function or between the members of a `type`, `enum`, `union`, `interface` or `extension`, and
the regions nest. The arm compiled is the first whose condition holds, or the `#else` arm where none does; the condition of
an `#elseif` after the arm taken is not read, and an `#elseif` after the `#else` is never compiled. A condition combines
`os(Windows)`, `os(Linux)`, `os(Macos)`, `os(Wasi)`, `arch(x64)`, `arch(arm64)` and `arch(wasm32)` (an argument of another
name is false, and the case of the argument does not matter) with `not`, `and`, `or` and parentheses (`or` binds loosest).
The target is `ast.Target` (`maxon-bin/ast/target.maxon`), the one place that names it, which a project holds as its
`target`: the one `--target` names, or the compiler's own host. `testing(...)`, `rcSanitize(...)` and `leakReport(...)` are
flags this compiler does not have, so each holds for `false` only; `debugstream(true)` holds in a build given
`--debugstream` and `debugstream(false)` in any other, as maxon's. `bootstrap(true)` holds in a build by a seed, given
`--bootstrap`, and `bootstrap(false)` in any other: where the seed's library and the tree's differ in something the
compiler's own code uses, the code writes the seed's spelling under `#if bootstrap(true)` and the tree's under `#else`
(`maxon-bin/AGENTS.md`, "Building and testing"). Any other function in a condition is `E2064`; a condition that does not
read, or that text follows on its line, is `E2065`; an `#if` with no `#endif`, or an `#elseif`, an `#else` or an `#endif`
with no `#if`, is `E2063`; a `#` word that is none of the four, `#ifos` among them, is `E1009`. The directives are resolved
over the tokens of a module before anything reads them (`resolveDirectives`, `maxon-bin/syntax/directives.maxon`), so a
branch that the target leaves out is lexed, and so still has to be lexed cleanly, but is not parsed or resolved, and nothing
of it exists. A condition inside such a branch is not read at all. The lexer gives each of the four directives a token of
its own, and the branch's own indent and dedent tokens go with them; a body whose every line was in a branch that is left
out has no body.

A directive starts its line, and the code of a branch is indented one tab deeper than the `#if`: every line of it, so a
branch cannot hold the `end` of a block that opened before it, and an `#elseif`, an `#else` or an `#endif` is no deeper
than the `#if` (`E2010` where either is not so). `fmt` indents a branch that is written without its tab, and writes a directive
that stands left of its `#if`, or in the indentation of the branch, under the `#if`. It refuses, as a file that does not parse, one where
moving lines cannot make the layout: a directive inside a block that its branch opens, or a branch that closes a block the `#if` stands in.
`fmt` writes the lines of a directive at the indentation of the code around the `#if`; no blank line after an `#if`, an
`#elseif` or an `#else` or before an `#elseif`, an `#else` or an `#endif`; and the blank lines before an `#if` and after an
`#endif` those the line the `#if` stands for would have (one between top-level declarations, one before a function of a
type). The formatter lays out every branch, as it only moves whitespace: a branch that the target leaves out has to parse
too for `fmt`, and `fmt --check` over a program says the same on every target. A branch holds whole declarations, members or
statements. Every block opened inside a branch must end in that same branch. A branch cannot close a block
opened outside it. Both checks apply even when the target leaves the branch out (`E2010`). The blocks are counted from the
words of the lines, so where they do not balance the file is parsed up to that point with the branch taken, and the first
syntax error in that branch, its nested directives included, or a lexical error there, is reported in place of the
imbalance. An error outside the branch does not take its place.

A `test 'prose name'` declaration (`end 'prose name'` repeats the name) is a function that no program calls, in a file of
tests, whose name ends in `.maxtest`; anywhere else it is `E2058`, and an empty name is `E2059`. `test` is a word of the
language only at the start of a declaration and before a quoted name. A test takes no parameters and returns nothing (the
parser asks for the end of the line after its name), and compiles to a function named `__test_` and its name with every
character that is no letter, digit or underscore made an underscore: two tests of a module that compile to one name are
`E3107`. A test is parsed, resolved and checked, and its body is held to Maxon's rule that it handles every error it raises:
every test implicitly `throws TestFailure`, the library's (`stdlib/testing/testing/Testing.maxon`), as maxon's tests do, so a module that
declares a test depends on the testing module and reaches it (`ast.UnwrittenNeed.testing`; a module of the library names it by its
scan, `project.LibraryScan`). A call that throws needs no
`try` in a test body (a closure written in it is an ordinary function), and a bare `try` takes an error of any type: a `TestFailure`
leaves the test as it is, and any other error that a call, a `throw` or a built-in operation raises (`pop()` of an empty array, a conversion out of
range, a send to a service that has stopped) writes maxon's report of it to standard error (the error's type, its case, the
file and the line of the operation, between the protocol's markers) and leaves the test as `TestFailure.assertion`
(`ir.leaveTest`), so a test throws exactly `TestFailure`. No program is made of a
test: lowering leaves it out. `build`, `execute` and `check` read the `.maxon` files
of a directory only, so a `.maxtest` file is no part of a build, and `fmt` lays out `.maxtest` files as it does `.maxon` ones;
a project held in memory, as a spec test's files, names its files itself and its `.maxtest` files are checked with the rest.
`maxon test <dir>` is the test runner (`maxon-bin/driver/testrun.maxon`: `TestCommand`,
`TestDispatcher`, `SelectedRun`, `TestExecutor`, `TestProtocolReader`, `TestRunReport` and `TestRender`). It finds the tests
of the files of tests under the directory from the parse of each file for the run's target, the build's own view of its `#if`
branches, and the tests that a branch the target does not build holds from a parse of every branch: those it never compiles,
selects or runs, and it counts and names them (`discoverTests`). Where a file of tests does not parse, the run compiles the
program all the same, so its diagnostics are those every compile of it gives, runs no test and exits 2; a `--list` that builds
nothing gives the parse's diagnostics alone. A syntax error in a branch that the target does not build is no error. It copies every source file of the project around the
directory (its root is the source root of the project it is in, `driver.projectOfPath`) into a staged tree of the run's own,
`<dir>/.maxon/test/scratch-<space>-<pid>/staged` (`<dir>/.maxon/test/<file>/scratch-<space>-<pid>/staged` for one file of tests), in the run's
scratch directory in the build directory, named by the runner's pid space and process id (`scratch.ownAfterSweep`), so that two runs of one directory at once never
empty each other's (`RunScratch`); it is removed with that directory as the run ends, and a run that was killed leaves it for
the next run's sweep of the scratch of runs that have ended. It sits under a `.maxonignore` marker that keeps it out of any build;
appends to the copy of each file of tests a dispatcher, `__maxon_test_file_<n>(selection)`, which runs each selected test
between a begin and an end marker on standard error until one fails; and writes the entry, `__maxon_test_main`, which reads
`--select=`, calls each file's dispatcher and exits 3 at the first that had a test fail. In what the compiler writes, a
bare name means the library's whatever the program declares, and a module's name the module when a runner of it is
called (`resolve.compilerLookup`), and no member that an extension of the program's adds is seen
(`ast.seesExtensionOf`), so no declaration of the program's takes a name of the generated code
(`tests/servers/cli/test-runs-tests-beside-declarations-of-the-names-its-runners-call.maxtest`). A failed test is the last that its
process runs: the process owns what a test can leave (a pinned thread, a lock, a socket, an environment variable, a service),
so its end is the one point that gives all of it back, and it is `main`'s ordinary return, which keeps the leak check. It
compiles the staged tree with that entry (`Options.entry`; the names the compiler wrote are the
only `__` names a file of the program may declare, `Options.minted`), and the copy of the compiler's own source is compiled as the
compiler is (`Options.stagedFrom`). maxon puts the entry at the project's root; here it sits beside the copy of the directory's
own files, because a compile of tests compiles only the modules it reaches, and the root's `main`
of a project such as `maxon-bin/` names every module. The dispatcher writes the protocol's lines itself, where maxon's calls its
`__MaxonTestRun`, which every module of tests would then name and which names them. The executable is `maxon-test` beside the
staged tree (`<dir>/.maxon/test/maxon-test` for `--list --build`, which delivers it and so builds it where it outlives the run);
the runner starts it once for each file of tests with that file's selection and a deadline,
reads the markers, and attributes a process that died to the test that began and never ended (CRASHED), runs the tests that a
process did not reach, those after a failed test or a crash, in a new process, and reports a test the remaining runs never
reached as DID NOT RUN. A dispatcher begins no test but the first once half of its process's deadline has gone since the
entry read the clock, the bound that the runner gives it with `--begin-within=<ms>`: it writes a record that says so and
returns, the process comes to its own end with every check made there, and the runner runs the tests not begun in another.
A process past its deadline is ended: the tests that had told their end keep their results, the one
under way runs again in a process of its own, where it is TIMED OUT, with its output and the error that had failed it, if it
outlives the deadline there, and those not begun run together in another (`judgedKeepingEnded`). The runtime of an executable
of tests writes one record more, the last act of the exit door at an end that `main`'s return or `Process.exit` gave
(`runtime/output.maxon`, `testEndWrite`; every other build calls an empty hook in its place, copied as nothing, `ir.testEndSwaps`), with the token of its
launch, which no process that a test starts is given: a process without it died, by a panic, a fault or a signal, whatever its
exit code. Where its last test had ended, that test is CRASHED, or keeps its own failure, with how the process ended and what
it wrote of its end (`withProcessEnd`, in `maxon-bin/driver/testjudge.maxon`, whose `judgedLaunch` judges a launch's tests
for this run and for the one test that `maxon dap` launches); a test that was running when the process died and has nothing else to show says how
the process ended too. A process whose exit code is lost (`LaunchEnd.lost`) has no end to judge, only its records: a test
that told its result keeps it, the one under way is CRASHED and told of the loss, each is DID NOT RUN where none began, and
the run fails, since the leak verdict went with the code. Standard output and standard error may each reach 16 MiB.
A byte past either limit ends the process's run (`StartedRun.cut`). A process of several tests whose standard error passed
its limit is judged as one past its deadline; one whose standard output did, which holds no record, has each test run again
alone. A test that exceeds either limit alone is FAIL even if it reported success. The report
names the stream and the limit. `corpus` and `spec-test` fail such a program whatever its case compares.
The record comes after the exit claim, so a panic that begins as `main` ends either
ends the process, and there is no record, or writes nothing. The executable of tests counts its allocations (`--count-allocations`), so a process that ends with a box live
exits with the runtime's leak code, 99 (maxon's runtime has 101); a leak names no test, so as maxon's `TestExecutor` does, the
only test of such a process is LEAKED, and with more each test that passed is run again in a process of its own
(`resultRunAlone`), and a run alone that does not pass is that test's result, whatever stopped it: a failure of its own is
FAIL, a leak LEAKED, with what the process wrote outside any test, which says what leaked, and a death, a deadline or a
failed start CRASHED, TIMED OUT or DID NOT RUN. Such a result has a line that says the test passed beside the other tests
of its process and what that process then did (`note` in `--json`). A test that passes alone keeps its result, as does one
that had failed already, and only where each of several tests passed both times is every one LEAKED, with
maxon's report that names the tests of the process, then what the process wrote outside any test.
Each launch is given a token (`--descendant-token=`, the runner's process id,
a dash and the time), and on macOS `MAXON_TRACK_DESCENDANTS=A<token>`, which arms the runtime's end of the process groups the
process holds once it ends (`runtime/Process.maxon`); after each test the dispatcher ends what the test left running
(`Process.endDescendants`; a wasm32-wasi program starts no process, so its dispatcher ends none) and writes a frame of each,
`@@maxon-spec@@!<pid> <name>`, a tab and the token, and the count in the test's end marker. The launch ends the process's tree the moment it sees the process exit, however it ended
(`Configuration.endsTreeAtExit`, `launch.maxon`'s `startedRun`), and names each process it ended. The runner takes the frames that
carry this run's token out of the output (maxon's `StderrAudit`; one with no token or another run's is a child's output that a test
echoed): a test that left a process fails with maxon's `the test left N process(es) running: ...; wait for the end of every process it starts
before it ends, on its handle (the one its start gave, or `ProcessIdentity.open()`, then `waitExit`)`, one whose frames and count disagree fails with maxon's count report, what the end at the exit named goes to the
test that began and never ended (one that took the process down, which is CRASHED with the report), and processes left at the end
of a process whose tests all passed are traced as a leak is, by running each test alone. Every launch is given the run's hash pins too, `MAXON_HASH_SEED` (the
one the runner's environment pins, or 16 hexadecimal digits drawn for the run) and `MAXON_HASH_TIER` (the one it names, or `aes`
where the processor has AES and else `software`), which the executable honours (`--hash-env`), and each failure's report ends with
them, as maxon's does (`HashPins`; in `--json`, `hashSeed` and `hashTier`). Each launch has two scratch directories, empty when it
starts, which the library's `TestScratch` names from `MAXON_TEST_SCRATCH` (`outsideCheckout()`, in the system's temporary area) and
`MAXON_TEST_PROJECT_SCRATCH` (`insideProject()`, in the build directory), and which the runner removes when it ends
(`Directory.removeTree`, with the bounded wait for a busy file of the staging): a process whose tests passed and that left an entry
there is traced as a leak is, and its test fails with maxon's report, a line `left MAXON_TEST_SCRATCH/<name>` for each entry. A run
removes first the scratch directories that runs whose runner has ended left (maxon's `EndedRunDirectories`). A panic is uncatchable, so a test that panics is CRASHED, not FAIL: of the 83 files of tests there were when the runner came, 82 use
`panic` (63 of `maxon-bin/`, 1 of `tools/convert/`, 14 of `tools/gen/` and 4 of `tests/modules`), as this compiler wrote them before `Expect`. An executable of tests
never looks for a standard library, runtime or compiler source beside it: only the compiler's driver does, once when it starts
(`project.findHome`), and passes the `ast.Home` it found down to every project it loads (`Options.home`, `Project.home`). A test
that compiles as the build does finds the home of the checkout it runs in by the same discovery, from its working directory
(`project.homeFrom`), and one that compiles with a library of its own has none (`ast.Home.none()`) and names that library
(`project.addLibraryFrom`, `addLibraryFiles`), so what it does never depends on where its executable lives. The report prints each file's tests as
maxon's does, the failures' details, the counts and the times, and `--no-timing` leaves the times out so that two runs print the
same. The library's `TestFailure`
is the error an assertion throws, and its `Expect` the assertion library a test body calls: each matcher prints its report to stderr at the call (`__Builtins.writeReport`; inside a `parallel` loop in index order, see "The parallel loop") and throws `TestFailure.assertion`, with the caller's file and line from `__file__` and `__line__` (see "Default parameter values, static fields, default throws and fallthrough"). Its generic matchers need their type to be `Stringable` as well as `Equatable` or `Comparable`, since a generic body is checked once against its bounds (as maxon's, which checks each instance, needs it of the types it is called on).

The language has no attributes: maxon's `@heap` before a `let` or a `var` is not taken (see "Where it differs from
Maxon").
