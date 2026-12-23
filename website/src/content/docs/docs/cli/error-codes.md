---
title: Error Codes
description: Every diagnostic code the Maxon compiler reports, grouped by compilation stage.
sidebar:
  order: 7
---

Every diagnostic the compiler reports carries a code, as in `error E3014: path:line:column: message`. The leading digit names the compilation stage that raised it. This page lists every code the compiler defines, grouped by stage, with what it refuses and the messages it reports it with (maxon-bin/diag/codes.tsv and messages.tsv).

## Lexer (E1xxx)

### E1002 — `lexerUnterminatedString`

A string literal, or an interpolation in one, is not closed before its line or the source ends.

The compiler reports it as:

- `Unterminated string literal`

### E1004 — `lexerInvalidEscape`

An escape in a literal is malformed, a byte string holds a character that is no byte, or the source is not well-formed UTF-8.

The compiler reports it as:

- `Codepoint {codepoint} exceeds the byte range 0-255 in byte string literal; use a {escape} hex escape to embed a raw byte`
- `Malformed UTF-8 in {literal}: a surrogate (U+D800 to U+DFFF) or an invalid byte sequence is not a Unicode scalar value`
- `Invalid {form} escape '{text}': expected {digits} hex digits in {literal}`

### E1006 — `lexerUnescapedBrace`

An interpolation is not closed on its line and a quote follows its brace, so the brace was meant as text and is written escaped.

### E1007 — `lexerUnterminatedBlockComment`

A block comment is not closed before the source ends.

The compiler reports it as:

- `Unterminated block comment`

### E1009 — `lexerUnknownDirective`

A '\#' and the word after it are no directive the language has, as in '\#ifos(Windows)', where the '\#if' runs on into the word after it, or a shebang line stands anywhere but at the start of the file.

The compiler reports it as:

- `Unknown compiler directive '#{name}'`

### E1010 — `lexerUnexpectedCharacter`

A character that starts no token of maxon's is outside a comment and a string literal: one of ?;\|\&$%\~^ and the backtick, or a non-ASCII one, since a name is ASCII.

### E1900 — `controlCharacter`

The source holds a control character other than a tab, a newline and a carriage return before a newline.

### E1901 — `lineSeparator`

The source holds a Unicode line terminator other than the newline: NEL (U+0085), LS (U+2028) or PS (U+2029).

### E1902 — `bidiControl`

The source holds a bidirectional control character (U+202A to U+202E, U+2066 to U+2069), which can make code read otherwise than it compiles.

### E1904 — `sourceUnreadable`

A file the compile is asked to read, the path it was given or a source file of the project, does not exist or cannot be read; it holds no source to check, so name a file that exists and that the compiler may read.

The compiler reports it as:

- `cannot read '{path}': the file must exist and be readable`

### E1905 — `pathInNoRoot`

A path given to `test`, or a file of tests given to `check`, `fix`, `qualify` or `rename`, lies below a project file none of whose targets builds a source root that holds it; name a path below one of the roots the message lists, or make a target build a root that holds it.

The compiler reports it as:

- `'{path}' lies in no source root of {projectFile}, whose targets build {roots}: name a path below one of them, or make a target build a root that holds it`

### E1906 — `listWithResultsFlag`

`spec-test --list` prints the tests a run would take and runs none, so it is refused with a flag that keeps, reads or judges the results of a run: `--record-passed`, `--require-passed`, `--save-results=` or `--replay-results=`. Give `--list` without the flag to list the tests, or leave out `--list` to run them with it.

The compiler reports it as:

- `--list runs no test, so it cannot be given with {flag}, which acts on the results of a run: leave out {flag} to list the tests, or leave out --list to run them`

### E1907 — `placeReachedTwice`

A project reaches one directory or file by two spellings, at least one of them through a symbolic link or a junction inside the project: a link to a directory the project already holds, to one of its ancestors, or two links to one directory. A project reaches each place once, so the second module would hold the same files; remove the link the message names.

The compiler reports it as:

- `'{through}' reaches through a link the place that '{other}' names, and a project reaches each directory and file once: remove the link`

### E1908 — `directoryUnlistable`

A directory of the project cannot be listed, or a symbolic link or junction in it cannot be followed, for the reason the system gave, which the message names: the walk of the project would compile less than the directory holds, so it is refused rather than read as empty. Make the directory readable, repoint or remove the link, or move the link under a name the walk leaves out (one starting with a dot, `bin` or `obj`).

The compiler reports it as:

- `'{path}' cannot be listed: {reason}`

### E1909 — `namedFileNotSource`

A file named to `fmt`, `dupescan` or `rewrite --single-line-if` is none of the files the command reads: a Maxon source (`.maxon`), a file of tests (`.maxtest`) and, but for `dupescan`, a driver file (`.maxproj` or `.maxtasks`) and a Markdown document (`.md`); or it is a file a generator writes (its first line starts `// Code generated by `) named to `dupescan` without `--include-generated`. Nothing would be done to it. Name one of those files or a directory to walk, or add `--include-generated`.

The compiler reports it as:

- `'{path}' is not {kinds}, the files this command reads: name one of them, or a directory`
- `'{path}' is a file a generator writes, which the scan leaves out: add {flag} to scan it`

### E1910 — `libraryTierLine`

A test of the library, a `.maxon` file below the `library` directory of a corpus of tests (`tests/library/`), or a support file of one (below `tests/support/library/`) has a `// tier:` line that names no tier of the library: its value is neither `stdlib`, the library's root, nor `stdlib/` and the directory of a module that `stdlib/files.txt` lists. The file is still checked, staged in the library's root; write `// tier: stdlib` or `// tier: stdlib/<module>` (`stdlib/net/tls`), or drop the line to stage it in the root.

The compiler reports it as:

- `tier line '{value}' names no tier of the library: write 'stdlib' or 'stdlib/<a module stdlib/files.txt lists>'`

### E1911 — `programHoldsTier`

A program reaches a directory or file of a tier of the compiler's home, its standard library or its scriptlib, through no link: the program's root holds the tier, as a program written in the directory of an install that holds `stdlib/` does, or lies in it. A tier is part of every program and never of one program's source, so its modules would be declared twice. Move the program out of the directory that holds the tier, into a directory of its own.

The compiler reports it as:

- `'{program}' reaches '{place}', a place of the compiler's {tier}, which is part of no program: move the program out of the directory that holds the compiler's {tier}`

### E1912 — `noSupportFile`

A program of the compiler's own corpus of tests has a `// with:` line that names no support file. A support file is a `.maxon` file below `tests/support/`, named by its path there with `/` between its parts and without the extension, spelled as the file is: `// with: with_directive` is `tests/support/with_directive.maxon`. The program is still checked, without that file; correct the name, or write the support file.

The compiler reports it as:

- `'{name}' names no support file: write the path of a '.maxon' file below 'tests/support/', without the extension`

## Parser (E2xxx)

### E2001 — `parserUnexpectedToken`

The parser met a token that cannot appear at this point.

The compiler reports it as:

- `'self' can only be used inside instance methods`

### E2003 — `parserExpectedType`

A type is needed of a kind the name does not have: a typealias implements a ranged typealias.

The compiler reports it as:

- `'{parentName}' is not a ranged typealias: a typealias implements one declared over 'int(low to high)' or 'float(low to high)'`
- `Cannot infer type for closure parameter '{name}'. Add an explicit type annotation.`

### E2004 — `parserExpressionError`

An expression is not well formed or not usable where it stands.

The compiler reports it as:

- `Undefined variable '{name}'`
- `Expected expression but got '{got}'`
- `Expected default value: a bool or string literal, 'Type.member', 'Type.member(...)', or an expression cast with 'as': 'var name = expr as Type'.`
- `A var cannot start from a bare number: write 'var name = expr as Type'.`
- `Cannot operate on {left} and {right}`
- `Function '{callee}' does not return a value`
- `Cannot negate {operand}`

### E2007 — `parserUnexpectedEof`

The parser reached the end of the file with a construct still open.

The compiler reports it as:

- `Unexpected end of input`

### E2008 — `parserMismatchedEndLabel`

A block's 'end' label does not match the label its header opened.

The compiler reports it as:

- `Mismatched end label: expected '{expected}', got '{got}'`

### E2010 — `parserExpectedToken`

A specific token was required here.

The compiler reports it as:

- `Expected {expected} but got '{got}'`

### E2011 — `parserLiteralOverflow`

An integer literal is outside every type it could have.

The compiler reports it as:

- `Float literal '{literal}' is outside the range of float`
- `Integer literal '{literal}' is outside the range of int (-9223372036854775808 to 18446744073709551615)`
- `Integer literal '{literal}' is above i64.max, so it needs an alias whose range admits it: write '{literal} as <alias>'`
- `A width or precision in format specifier '{spec}' is larger than {bound}`

### E2012 — `parserCircularDependency`

Something is defined in terms of itself: modules, constants, typealiases or default values in a cycle.

The compiler reports it as:

- `Circular typealias dependency: {chain}`
- `Circular dependency detected among global constants: {names}`
- `Circular default values: {names}; each is built inside the one before it, so building one never ends: give a value where the cycle leaves one out`

### E2013 — `assignToImmutable`

A change is made to a place that cannot be changed there: assigning a `let`, a `for` variable, a match binding or a `let` field; or changing one in place, by a store into a field, a call that mutates it or a `mutates` argument; or changing a let parameter, a `consumes` parameter, a read-only `self`, a capture, a value lent to be read or a temporary; or walking one of these with a `for` that moves on a cursor its collection lends. The message names the place and what to write: a rebinding says it cannot be reassigned, a `let` changed in place says to declare it `var`, a plain `for` variable says to write `for mutates`, and a binding of a match says to write `mutates` before it in the pattern where the arm could take it, and otherwise that it borrows part of the subject, so copy it into a `var` or change the subject itself. It also refuses a `mutates` binding whose subject is no place the function may change: a `let`, a parameter that is not `mutates`, a `let` field, a temporary, or `self` outside a `mutates self` method.

The compiler reports it as:

- `'{name}' is a let and cannot be reassigned`
- `'{spelled}' is a method, and a method cannot be assigned`
- `'{name}' is a let field and cannot be reassigned`
- `'{name}' is a let and cannot be passed to the 'mutates' parameter '{param}'; bind it to a 'var'`
- `cannot pass a literal to a function that writes parameter '{param}'; pass a 'var'`
- `cannot pass '{name}' to a function that writes parameter '{param}' in a closure: the closure holds its own copy of '{name}', so a write through '{param}' cannot reach the original; pass a clone()`
- `cannot pass an expression to a function that writes parameter '{param}'; pass a 'var'`

### E2015 — `parserUnsupportedFeature`

The source uses a construct this compiler does not implement, such as a static function outside a type.

The compiler reports it as:

- `Unsupported: reading '{name}' as a value here — it is a legal DECLARED name, but the token scans that re-derive Maxon's block structure read a bare '{name}' in this position as block structure and have no scope to tell them otherwise. Pass it under a different name, or read a differently-named binding`
- `Unsupported: deferring field '{field}' of 'type {typeName}' to a 'self.{field} = …' assignment — the field's type owns heap, and a deferred slot holds its value across control flow with no place to release it on a path that assigns and then leaves without building the '{literal}'. Give the field in the literal instead`
- `Unsupported: an empty array literal '[]' — its element type cannot be inferred; use 'Array with T' + '.create()' for an empty typed array`
- `Unsupported: a destructuring binding of {names} names against a tuple of {elements} elements (every element must be named)`
- `Unsupported: a destructuring binding of a '{valueType}' initializer (only a TUPLE can be destructured — 'let (x, y) = …' needs a right-hand side that is a tuple)`
- `Unsupported: field '{field}' of the '{structName}' backing, which case '{caseName}' of '{kindWord} {typeName}' writes no value for — a struct backing supplies one constant PER CASE for every field, defaults included, because reading one field selects it from every case`
- `Unsupported: the constant written for field '{field}' of the '{structName}' backing, which is declared '{fieldType}' — a backing field takes an INT literal for an integer field, a 'true'/'false' for a 'bool' field, an int or float literal for a float field, '<ThatEnum>.<case>' of THAT enum for a field of a declared enum, and a nested constant of THAT type (a literal or a factory call) for a field of a declared 'type'`
- `Unsupported: parameter '{name}' with no type — the compiler infers an omitted parameter type only for a closure literal passed where the parameter is declared with a function type; every other parameter declares its type`
- `Unsupported: 'and fallthrough' into the payload-binding arm '{caseName}' of '{kindWord} {typeName}' — the preceding arm matched a DIFFERENT case, so on that edge these bindings would destructure a case the value does not hold (reading another case's slots, or a slot that arm already moved out and nulled). Fall through into a payload-free arm, or give this arm its own body`
- `'async' must be applied to a call — 'async f(…)' or 'async Type.staticMethod(…)' (got '{got}')`
- `'async {base}.…' spawns a method on a VALUE, and a spawn has no receiver: it starts a linked function by address on the argument words it is handed, and nothing carries a receiver or its ownership across the green-thread boundary. Spawn a free function or a 'Type.staticMethod(…)' that takes the value as an argument`
- `'async {callee}(…)' must return a value the green thread can carry in its one result word, or void — a 'float' result comes back in a floating-point register, which the start of a green thread never keeps, and a result held at an interface type or an opaque type parameter is released through a companion the green-thread struct does not carry. A managed String/struct/array result is accepted: it is one heap pointer, and the await takes the thread's reference`
- `an 'async' call takes only a local variable by reference, and '{root}' is not one: the coroutine writes it while the caller is free to run, and only a local can be lent until the promise is awaited. Copy it into a local 'var'`
- `'async {callee}(…)' — '{callee}' is a runtime intrinsic the compiler lowers in place, so it names no function a green thread could start at; call it directly, or spawn a function that calls it`
- `Unsupported: a counted 'for … in <lo> to|upto <hi>' range needs INTEGER bounds — got a '{kind}'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a 'float'/'String' by indexing an 'Array' over it`
- `Unsupported: a match EXPRESSION whose every arm diverges — each arm ends in 'panic(…)' or 'throws', so no arm reaches the merge and there is no value to give the binding or expression around it. Write it as a match STATEMENT ('then panic(…)' arms need no value), or give at least one arm a 'gives'`
- `Unsupported: a field access through 'self' in a method of 'enum'/'union' '{typeName}' — an enum/union declares no fields; a case's PAYLOAD is bound by a pattern ('match self 'k' … fail(reason) then …'), never read through the receiver`
- `Unsupported: a field access through 'self' in a method of 'extension {typeName}' — a primitive IS its value and declares no fields, so 'self' here is the {typeName} itself and has no members to read`
- `Unsupported: a field access on '{name}', which is declared '{declared}' and not a struct type (only a struct has fields)`
- `Unsupported: a member access '{member}' on a '{kind}' value — only a struct, a generic instance and the byte records ('String', 'Character') carry members here`
- `Unsupported: a default value on field '{field}' of 'type {typeName}', whose declared type is the type parameter '{param}' — a default is produced by a function compiled ONCE from this type's shared body, where '{param}' is an opaque word, so nothing written there can produce a value of it, and each instantiation may bind it to a different type. Declare the field at a concrete type, or give it a value at every struct literal of '{typeName}'`
- `Unsupported: '{word}' outside a type declaration ('Self' names the type whose body encloses it, and there is none here)`
- `Unsupported: a struct literal naming 'enum'/'union' '{typeName}' — an enum/union declares no fields to write; a value of it is a CASE ('{typeName}.<case>', or 'Self.<case>' from inside its own body)`
- `Unsupported: no requirement named '{method}' is provided by the constraints on type parameter '{param}' — a method call on a value whose type is an interface, or on a constrained type parameter, dispatches through a witness table, so the method has to be one that interface declares`
- `Unsupported: this 'Map''s {noun} is {column} — got a '{got}' value`
- `Unsupported: 'zeroed:' takes the literal 'true' or 'false' — whether a type has a zero value is decided where 'create' is written`
- `Unsupported: a method of the generic type '{typeName}' declaring type parameters of its own — declare it as a 'static function' or on a type with no 'uses' list`
- `Unsupported: '{typeName}' member '{member}' — the compiler provides {roster}; that list IS the surface, so nothing else is served here`
- `Unsupported: '{typeName}' member '{member}' is not provided: {why}; {instead}`
- `Unsupported: '{typeName}' has no method named '{method}': the methods of '{typeName}' are the members that the standard library's and the program's 'extension {typeName}' declare`
- `Unsupported: a field access through '{fieldName}', which is a struct-typed FIELD of the enclosing type (its box has to be loaded out of the receiver before it can be addressed)`
- `Unsupported: the value of '{message}' sent as a MESSAGE — it returns nothing and throws nothing, so it carries no reply slot and a send of it delivers no value. Send it as a statement, 'try <handle>.{member}(…) otherwise …', or give it a 'returns' clause or a 'throws' clause and 'try await <handle>.{member}(…)' resolves through a reply cell`
- `Unsupported: the value of '{typeName}.shutdown()' — 'shutdown' is the HANDLE's own method and not a message of '{typeName}', so no declaration says what it hands back and an expression has nothing to bind. Write '<handle>.shutdown()' as a statement: it closes the mailbox once everything already queued has run, and dropping the last handle does the same`

### E2016 — `parserInvalidCharacterLiteral`

A character literal is malformed: empty, holding more than one character, or with an escape it does not know.

The compiler reports it as:

- `invalid character literal: {reason}`

### E2025 — `matchFallthroughWithReturn`

A match arm that returns also says 'and fallthrough'.

The compiler reports it as:

- `match fallthrough with return: 'cannot combine 'fallthrough' with 'return''`

### E2026 — `matchNotExhaustive`

A match covers neither every case of its subject nor a default.

The compiler reports it as:

- `{subject} is not exhaustive: add a 'default' arm`
- `match on {kindWord} '{typeName}' is not exhaustive, missing: {missing}`

### E2028 — `matchTypeMismatch`

A match arm or a ternary branch has a type that the others do not, or a pattern does not match its subject.

The compiler reports it as:

- `ternary expression type mismatch: true branch is '{trueType}' but false branch is '{falseType}'`
- `ternary expression requires a bool condition, got '{got}'`
- `pattern type '{pattern}' does not match scrutinee type '{scrutinee}'`

### E2029 — `matchDefaultNotLast`

A match has an arm after its 'default' arm.

The compiler reports it as:

- `'default' case must be the last case in match`

### E2045 — `parserNonConstantInitializer`

A constant's initializer, or a raw value of an integer, float, string or character backing, is not known at compile time.

The compiler reports it as:

- `Function calls are not allowed in global variable initializers; '{callee}()' is not a constant expression`
- `Global initializer for '{name}' is not a constant expression: '{leftover}' cannot be evaluated at compile time`

### E2046 — `matchDefaultEnumMustThrow`

The default arm of a match over an enum or union does not panic.

### E2049 — `matchBlockStatement`

A match arm's action is a block statement.

The compiler reports it as:

- `block-opening statement '{keyword}' is not allowed in a match arm; use a function call instead`
- `block-form 'try ... end' is not allowed in a match arm; use a single-statement try form (e.g. 'try call()' or 'try call() otherwise panic(...)') instead`
- `block-form 'try ... otherwise 'label' ... end' is not allowed in a match arm; use 'otherwise panic(...)', 'otherwise ignore', or 'otherwise return/throw/...' instead`

### E2051 — `reservedIdentifier`

A declaration outside the library tier takes a name that starts with \_\_, which the compiler and the library tier keep for their own.

The compiler reports it as:

- `identifier '{name}' is reserved: declarations starting with '__' are reserved for compiler internals`
- `identifier 'self' is reserved: it is the implicit instance receiver and cannot be bound by user code`

### E2052 — `callFirstArgNamed`

A call labels its first argument.

The compiler reports it as:

- `the first argument cannot be named because its parameter has no default`

### E2053 — `callArgMissingLabel`

A call leaves a later argument without its label.

The compiler reports it as:

- `the second and later arguments must be named ('name: value')`

### E2054 — `shiftCountNegative`

A shift's count is a negative constant.

The compiler reports it as:

- `Shift count {count} is negative: a shift distance must be 0 or greater (a count of 64 or more is legal — it shifts every bit out)`

### E2055 — `genericBaseNotGeneric`

A 'with' follows a name that has no type parameters: a type that is not generic, an interface that declares no 'uses', a type parameter, or Self. A name that no declaration gives is an unknown type, whatever follows it. Delete the 'with' and its arguments, or declare the type parameters (for an interface, the 'uses') that they bind.

The compiler reports it as:

- `Type '{name}' has no associated types`

### E2056 — `genericArityMismatch`

A 'with' gives a generic type or an interface a number of type arguments other than it declares, or a generic interface is named in 'implements', 'extends' or a bound with no 'with' at all. Write one argument for each type parameter, or for an interface, one for each name of its 'uses': `Walker with Item`, `Iterable with (Element, Iter)`. An interface that extends a generic one declares its own 'uses' and passes them on: `interface Sub uses Element extends Base with Element`.

### E2058 — `parserTestOutsideTestFile`

A 'test' declaration is in a file whose name does not end in '.maxtest'.

The compiler reports it as:

- `a 'test' declaration is only allowed in a file whose name ends in '.maxtest'; rename '{file}' to '{renamed}', or move this declaration into one`

### E2059 — `parserTestEmptyName`

A 'test' declaration has an empty name.

The compiler reports it as:

- `a 'test' declaration's name cannot be empty`

### E2060 — `parserCallerLocationOutsideDefault`

'\_\_line\_\_' or '\_\_file\_\_' is written where it is no parameter's whole default value.

The compiler reports it as:

- `'{name}' is only valid as a function parameter's default value, where it expands to the caller's location at each call site. Declare a parameter such as 'at SourceLineNumber = __line__' or 'from String = __file__' and read the value from there.`

### E2061 — `genericBarePrimitiveArg`

A type argument is a bare int, which names no range; FullRangeInt names the whole range, and a ranged typealias a narrower one.

The compiler reports it as:

- `Cannot use bare type '{name}' as a type argument; use {fullRange} for the whole range, or a ranged typealias instead (e.g. typealias MyType = {name}(...))`

### E2062 — `genericFloatTypeArg`

A type argument is a bare float, which names no range; FullRangeFloat names the whole range, and a ranged float typealias a narrower one.

The compiler reports it as:

- `Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))`

### E2063 — `directiveUnbalanced`

A '\#if' has no '\#endif', or an '\#elseif', '\#else' or '\#endif' has no '\#if'.

The compiler reports it as:

- `Unterminated '#if' -- the region is still open at end of file. Every '#if' needs a matching '#endif'`
- `'{directive}' has no matching '#if'`

### E2064 — `directiveUnknownPredicate`

A '\#if' or '\#elseif' condition calls a function that is not 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream' or 'bootstrap'.

The compiler reports it as:

- `Unknown conditional compilation function '{name}'. Expected 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap'.`

### E2065 — `directiveMalformedCondition`

A '\#if' or '\#elseif' condition is not a combination of predicate calls, or text follows it on its line.

The compiler reports it as:

- `Malformed '{directive}' condition. Expected a predicate call -- 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap' -- optionally combined with 'and', 'or', 'not' and parentheses`
- `Unexpected text after the '{directive}' condition -- a condition ends at the end of its own line`

### E2067 — `builtinArgNamed`

A call labels an argument of a built-in function whose arguments are positional.

The compiler reports it as:

- `a builtin's arguments are all positional and cannot be named ('name:' labels a parameter, and a builtin has no declaration to have one)`

### E2069 — `fixedArraySizeMalformed`

The count of a fixed array is not an integer literal from 1 to 4294967295.

The compiler reports it as:

- `A 'FixedArray' element count runs from 1 to {limit}, and its element count is {count}`
- `A 'FixedArray' element count runs from 1 to {limit}, and the element count of a 'FixedArray' type is an integer literal, not '{spelling}'`
- `A 'FixedArray' element count runs from 1 to {limit}, and create's length is the constant {value}`

### E2070 — `ucdTableLabelUnknown`

A \_\_Builtins UCD table read names a table other than the one its intrinsic reads.

The compiler reports it as:

- `'{intrinsic}' reads the compiler-owned table '{table}'; the label '{label}' names no table it can read`

### E2073 — `unknownStaticMember`

A qualified name names a member its base does not declare.

The compiler reports it as:

- `type '{typeName}' has no static member named '{member}'`
- `'{base}' is {noun}, so '{base}.{member}' names no value: a static member is read through a concrete type`
- `'{typeName}' is a type parameter and '{member}' is an instance requirement of '{interfaceName}', so '{written}' names no static: call it on a value of type '{typeName}'`
- `'{typeName}' has no static method named '{member}' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an 'extension' of it, and no declaration of that name exists`
- `'{typeName}' has no static method named '{member}' — the compiler owns that type name, so the bare name means the compiler's type even where this module declares a type of that name, and a static of the compiler's type can only come from an 'extension' of it`
- `'{typeName}' has no static method named '{member}' — a primitive type's statics come from 'extension' declarations on it, and none of that name exists`
- `'{typeName}' static method '{member}' — the compiler provides {roster}`
- `'{typeName}' static '{member}' is not provided: {why}; {instead}`
- `'{typeName}' static '{member}' — the compiler provides {roster}; 'createCursor' is an INSTANCE method, so write it on a receiver`
- `'{typeName}' static method '{member}' — a cursor has no static surface at all, not even 'create()': one exists only because a '__ManagedMemory' handed it out, and 'createCursor()' is what mints one`
- `'{base}' is {noun}, so '{base}.{member}' names no value: a static member is read through a concrete type`

### E2074 — `nestedProjectFile`

A project file lies below another project's directory, and projects do not nest.

The compiler reports it as:

- `'{nested}' is a project file below the project '{outer}', and projects do not nest: move the nested project out of that project's directory`

### E2078 — `methodAsFunctionValue`

A method or a requirement is named where a function value is needed: write a closure that calls it, or, for the factory of a service, one that spawns it.

The compiler reports it as:

- `'{requirement}' is a requirement of '{interfaceName}', and a requirement is not a function value: it is reached on a concrete type that implements '{interfaceName}'`
- `'{spelled}' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives {spelled}(...)'`
- `'{spelled}' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.{method}(...)'`

### E2079 — `castOperandIsACast`

A cast's operand is itself a cast, written with or without parentheses.

The compiler reports it as:

- `a cast cannot take another cast as its operand — cast directly to '{target}'`

### E2080 — `returnInInitializer`

A return stands in the initializer of a module-level or static let, which is in no function to leave.

The compiler reports it as:

- `'return' has no function to leave in the initializer of '{binding}' — end a handler there with 'panic(…)', or give the 'try' a fallback value with 'otherwise <expr>'`

### E2081 — `blockLabelReused`

A block is labelled with the label of a block that encloses it, or with the name of the function, method or type that holds it.

The compiler reports it as:

- `Block label '{label}' is already the label of an enclosing block or declaration (line {line}, column {column}); an 'end '{label}'' could close either, so rename the inner block's label`

## Semantic (E3xxx)

### E3001 — `noMainFunction`

The program declares no 'main' function.

The compiler reports it as:

- `No '{name}' function found`

### E3002 — `mainWrongReturnType`

'main' returns a type other than ExitCode.

The compiler reports it as:

- `Function '{name}' must return ExitCode`
- `Function '{name}' must return ExitCode; every exported function of this file is a target or task, so make it return ExitCode, or remove '{word}' if it is a helper`

### E3004 — `callUnknownFunction`

A call names a function or method that does not exist.

The compiler reports it as:

- `call to undefined function '{name}'`
- `call to undefined function '{name}': nothing declares a binding, directory or type '{qualifier}'`
- `call to undefined function '{name}': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists`

### E3005 — `typeMismatch`

A value's type is not the type required where it stands.

The compiler reports it as:

- `type mismatch: 'expected {expected}, got {got}'`
- `Cannot throw '{got}' from function declared to throw '{expected}'`
- `Cannot cast a value of type '{got}' to '{expected}': a cast does not freeze a value — freeze it with 'freeze(value)' before the cast`
- `Cannot cast a value of type '{got}' to '{expected}': a cast does not thaw a frozen value — copy it out with 'thaw(value)' before the cast`
- `type mismatch: 'expected {expected}, got {got}' — cast the value with 'as {expected}'`
- `cannot assign a value of type '{got}' to {place}, which holds '{expected}'`
- `cannot assign a value of type '{got}' to {place}, which holds '{expected}' — cast the value with 'as {expected}'`
- `argument type mismatch for {label}: expected '{expected}', got '{got}'`
- `argument type mismatch for {label}: expected '{expected}', got '{got}' — cast the argument with 'as {expected}'`
- `'{callee}' requires an argument of type {expected}, but its argument is {got}`
- `'{callee}' requires an argument of type {expected}, but its argument is {got} — cast the argument with 'as {expected}'`
- `'{expected}' does not hold every value of '{got}': cast it with 'as {expected}', which fails or converts a value outside '{expected}', or give it a type that '{expected}' holds`
- `'{expected}' holds every value of '{got}', but the two are distinct types: cast it with 'as {expected}'`
- `a member of an extension of 'int' is compiled ONCE for every integer type, so its 'Self' is none of them in particular: convert the value first, with 'try <value> as {expected} otherwise ...', which fails where the receiver's value is outside '{expected}'`
- `type '{got}' does not implement interface '{iface}'`
- `argument type mismatch for {label}: type '{got}' does not implement interface '{iface}'`
- `cannot assign to {place}: type '{got}' does not implement interface '{iface}'`
- `return type mismatch: type '{got}' does not implement interface '{iface}'`
- `'{typeName}' implements '{head}', where '{wanted}' is wanted`
- `Cannot return '{got}' from function declared to return '{expected}'`
- `type mismatch: '{name}' declares no return type, so it cannot return a value`
- `Value {value} is outside the range of '{alias}' (float({low} to {high}))`
- `Value {value} is outside the range of '{alias}' (int({low} to {high}))`
- `The constant receiver '{constant}' of '{method}' takes the signed word int({low} to {high}), which binds 'Self', and the argument '{argument}' of '{param}' is outside it; cast the receiver to a type that holds both, as '({constant} as Full).{method}({argument})' with 'typealias Full = int(0 to u64.max)' does`
- `The constant receiver '{constant}' of '{method}' takes the word int({low} to {high}), which binds 'Self', and the argument '{argument}' of '{param}' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number`
- `The constant receiver '{constant}' of '{method}' is an integer, which binds 'Self' to the signed word int({low} to {high}), and the argument '{argument}' of '{param}' is a float; give the receiver a float type, as a float literal or a cast to a float typealias does`
- `The result of {operation} is outside the range of '{alias}' (int({low} to {high}))`
- `Value {value} is outside the range of '{alias}' (bits({width}))`
- `otherwise value {value} is outside the range of '{alias}' (int({low} to {high}))`
- `otherwise value {value} is outside the range of '{alias}' (bits({width}))`
- `Integer range 'int({low} to {high})' is empty: its upper bound is below its lower bound`
- `Mismatched type bounds: '{low}' and '{high}' must reference the same type`
- `Integer range cannot span both negative values and above i64.max: 'int({low} to {high})' is not representable in 64 bits; use 'i64.min to i64.max' or '0 to u64.max' instead`
- `type mismatch: 'cannot compare {left} with {right}'`
- `cannot compare two values of '{type}' with '{op}': '{type}' declares no 'equals', so the comparison would be answered by the two values' addresses; declare 'equals', or compare the contents explicitly`
- `Operator '{op}' dispatches '{method}', which returns '{returned}' — an equality operator requires the 'bool' result 'Equatable' declares`
- `operator '{op}' requires both operands to be the same type (both bool or both int)`
- `'{keyword}' requires a bool condition, got '{got}'`
- `throw requires an error enum value`
- `Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)`
- `Cannot cast to bare 'int'. Define a typealias with range constraints, e.g., 'value as MyInt' where 'typealias MyInt = int(0 to 100)'`
- `Cannot cast to bare 'float'. Define a typealias with range constraints, e.g., 'value as MyFloat' where 'typealias MyFloat = float(0.0 to 1.0)'`
- `Cannot use bare 'float' as a type. Define a typealias with range constraints, e.g., typealias MyFloat = float(0.0 to 1.0)`
- `no common integer type for {low} and {high}: cast the elements to an alias`
- `operator '{op}' is not defined for type '{typeName}'`
- `operator '{op}' requires integer operands, but this one is {operand}`
- `operator '{op}' requires both operands to be the same type: '{left}' and '{right}' are different typealiases — cast one side with 'as'`
- `match arms give incompatible types: '{got}' vs '{expected}'`
- `Operator '{op}' requires type parameter '{typeParamName}' to be constrained with 'where {typeParamName} is {interfaceName}'`
- `Type '{typeName}' does not conform to {interfaceName}`
- `Tuple has {elements} elements but destructuring has {names} bindings`
- `a function value is only usable where a function type declared with 'typealias' is expected`
- `cannot assign a value of type 'function' to {place}, which holds '{expected}': {hint}`
- `cannot pass a value of type 'function' as argument {label}, which holds '{expected}': {hint}`
- `Cannot return 'function' from function declared to return '{expected}': {hint}`
- `function type mismatch assigning to {place}: expected '{expected}', got '{got}'`
- `function type mismatch in return: expected '{expected}', got '{got}'`
- `one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known`
- `a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known`
- `argument type mismatch for {label}: expected '{expected}', got 'type parameter': {reason}`
- `'await' requires a promise value from 'async', got {got}`

### E3006 — `duplicateDefinition`

A name is declared twice where only one declaration is allowed. Fields, cases, instance methods, static functions, static lets and nested typealiases share one namespace on a type, including in extensions. A name the compiler reserves for the type also counts. Examples include clone on a record, fromName and allCaseNames on an enum or union, fromRawValue and allCases on an enum, and unionCases on a union. A case of a union or a message in a generated union must also avoid the names its companion enum reserves. Give each member its own name.

The compiler reports it as:

- `Duplicate field '{member}' in type '{typeName}'`
- `Duplicate method '{member}' in type '{typeName}'`
- `'{member}' names both a field and a method of type '{typeName}'`
- `Duplicate requirement '{member}' in interface '{interfaceName}'`
- `local '{name}' shadows self field '{typeName}.{name}' — rename the local to avoid silent type confusion at every read/write keyed on the name`
- `Duplicate {noun} '{name}': '{qualified}' is already {taken}; give the {noun} a name of its own`
- `duplicate definition of '{name}' — already declared as '{keyword} {name}'`

### E3008 — `symbolNotExported`

A declaration is named from a module its visibility does not reach: by a qualified name, or by its bare name in an extension of its type, where a static let or typealias of the type is the member the name means and outranks the module's own declaration of that name. Mark it `export` (or `public` for a module under the directory), or, where the module's own declaration is the one meant, rename it or write it with its module's name. It is raised between a program's own modules and inside the standard library, whose files the author can edit. A program that names a declaration of the standard library that it cannot name is told what it is told of a name that nothing declares (E2004, E3004, E3011, E2073 and their like): for the program the declaration does not exist.

The compiler reports it as:

- `function '{name}' is not exported`

### E3009 — `semanticUnsafeCast`

A cast or a conversion between number types that loses what the value is: a float to an integer.

The compiler reports it as:

- `cannot implicitly convert 'float' to '{alias}': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)`
- `function type mismatch in cast: expected '{expected}', got '{got}'`
- `Cannot cast from {source} to {target}`
- `Cannot cast from {source} to {target} — {remedy}`
- `an integer is not a case; use '{enumName}.fromRawValue(raw)', which throws 'noSuchRawValue' for a value no case carries`
- `a union value is built by its case constructor`

### E3011 — `unknownType`

A named type resolves to no type: nothing declares it, and it is none of the types the compiler makes for a service or an interface (its handle, owner or request union, or a message's sendError or awaitError) that the one named has. The message says why such a member is missing. Declare the type, or name one that exists.

The compiler reports it as:

- `Unknown type '{typeName}'`

### E3013 — `missingReturn`

A function that returns a value can reach its end without returning one.

The compiler reports it as:

- `missing return statement: '{name}'`
- `missing return value: '{name}' declares a return type, so every 'return' must carry a value`

### E3014 — `unexportedFieldAccess`

A field is read, written or given a value from a module its visibility does not reach: by `value.field`, by its bare name in an extension or in a closure inside one, by `self.field = value` in a static function of an extension, as a field of a record literal that an extension writes with `Self{...}`, or as a field of an enum or union's raw value. Mark the field `export` (or `public` for a module under the directory), or reach it through a method or a static function of the type's own directory. A program that names a field of a standard library type that it cannot name is told that the type has no such field (E3018), or, by its bare name, that the name is undefined (E2004).

### E3015 — `semanticUnknownInterface`

An 'implements' clause names an interface that does not exist.

The compiler reports it as:

- `type '{typeName}' implements unknown interface '{iface}'`

### E3016 — `semanticPartialInterfaceImpl`

A type says it implements an interface but lacks or mismatches a member, or meets a requirement of a conditional conformance with a method that an extension adds under a `where` that neither the conformance's conditions nor the declaration of the type parameter gives: an instance that meets the conditions would have no such method; or meets one with a built-in or library method whose bounds on the type's parameters (a promise's cancel, the awaitAny of Slots) or, for an elementwise one (equals, contains), on its elements the conformance's conditions do not give: a call through the interface sees the requirement alone; or with a built-in method checked where it is called (the awaitAny of an array, the word reads and writes, the get and set of a Table or a SideTable, whose key nothing tests at run time), which a call through the interface skips. Declare the conformance with that `where`, add the method in the extension that declares it, or wrap a built-in type in one of your own whose method calls the built-in one. A method of a standard library type that a program cannot name meets no requirement of a conformance that the program declares: the message says that the type has a method of that name which its module does not export, and the extension declares the program's own.

The compiler reports it as:

- `Partial interface implementation: type '{typeName}' is missing {count} method(s):`
- `Partial interface implementation: type '{typeName}' has {count} method(s) with wrong signature:`
- `Type '{typeName}' used in string interpolation must have a toString method`
- `Type '{typeName}' used in string interpolation with a format specifier must have a 'toString(format String)' method`

### E3017 — `semanticWhereConstraintViolation`

A type argument does not meet the bound its type parameter declares where that is decided: at the call that binds it; for a type argument of a generic type that implements the bound's interface, where that conformance is decided, which carries a conformance for each bound of the type's declaration and each condition of a conditional conformance, from the module that binds the type argument; and at a call of a method on an instance of a generic type, which carries one for each bound of the type's declaration from the module of the call. A conformance the deciding module does not see, or a type parameter whose bounds do not say it, is refused there, in a generic body whether anything calls it or not: declare an extension that adds the conformance in that module, or the conformance in the module that declares the type or the interface, or add the bound. A type argument for an interface that extends Copyable or Droppable, and an instance that uses a conformance whose `where` names one, must have that capability itself, whatever a conditional conformance says: end the value instead of passing it where it would be copied or dropped. A frozen value meets a bound only where every call through it can run on the contents, which are immutable and shared, and a method of an interface's extension, called through a bound on a frozen value, is held to the same at the call: it reads its receiver, gives no Self, and takes Self only as a let parameter; give the generic code an owned value, thaw(...).

### E3018 — `semanticUnknownField`

A field access names a field the type does not have.

The compiler reports it as:

- `type '{typeName}' has no field named '{fieldName}'`
- `field '{fieldName}' of '{typeName}' is initialized twice by this literal`

### E3030 — `enumDuplicateCase`

An enum declares a case name twice.

The compiler reports it as:

- `duplicate enum case: '{caseName}'`

### E3031 — `enumDuplicateRawValue`

Two cases of an enum or a union have the same raw value, a named constant being judged by the value it holds, as a literal is.

The compiler reports it as:

- `duplicate raw value: '{rawValue}'`

### E3032 — `enumRawValueTypeMismatch`

The raw values of an enum or a union are not all of one kind (integers, floats, strings, characters or values of one type), or are integers that no one 64-bit integer type holds.

The compiler reports it as:

- `raw value type mismatch: 'expected {expected}, got {got}'`
- `raw value type mismatch: no 64-bit integer type holds both {low} of '{lowCase}' and {high} of '{highCase}'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max`
- `raw value type mismatch: '{caseName}' counts up to {value}, which is above u64.max; write its raw value`

### E3034 — `enumUnknownCase`

A name is not a case of its enum or union, or a constant argument of fromRawValue is no raw value of any case.

The compiler reports it as:

- `unknown {kindWord} case: '{caseName}'`
- `no enum case with raw value '{value}': '{enumName}'`

### E3035 — `enumWrongBindingCount`

A match pattern binds a different number of values than its case carries.

The compiler reports it as:

- `wrong binding count: '{caseName}' expects {expected} associated value(s), got {got}`

### E3036 — `callArgCountMismatch`

A call passes a different number of arguments than the callee takes.

The compiler reports it as:

- `'{callee}' expects {expected} argument(s) but {got} were provided`

### E3037 — `callUnknownArgLabel`

A call's label names no parameter of the callee.

The compiler reports it as:

- `'{callee}' has no parameter named '{label}'`

### E3038 — `callDuplicateArg`

Two arguments of one call are for the same parameter.

The compiler reports it as:

- `duplicate argument for parameter '{paramName}' of '{callee}'`

### E3054 — `mainCannotThrow`

'main' is declared 'throws', with no caller to handle the error.

The compiler reports it as:

- `{name} cannot throw: '{name}'`
- `{name} cannot throw: '{name}'; every exported function of this file is a target or task, so remove its 'throws' clause, or remove '{word}' if it is a helper`

### E3057 — `throwingFunctionRequiresTry`

A call that can fail is made without 'try' where nothing catches the failure, or an operation or conversion the range analysis cannot prove inside the range of its type: for ExitCode, the range of the target compiled for.

The compiler reports it as:

- `throwing function requires try: '{name}'`

### E3059 — `errorTypeMismatch`

An error goes where nothing takes an error of its type: a 'try' or 'throw' with no caller to pass it to, or one that throws another, or the value after the 'otherwise' of a 'try' whose type is not the one expected.

The compiler reports it as:

- `type mismatch: 'a 'try' used for its value needs a value on the error path too, but this 'otherwise' handler catches the error without producing one ('otherwise ignore', or a handler block that runs off its end) — give it a fallback value with 'otherwise <expr>', or make every path of the handler terminate ('return'/'throw'/'break'/'continue')'`
- `type mismatch: 'otherwise type '{given}' does not match expected type '{expected}''`
- `type mismatch: 'a void 'try' (its call returns nothing) cannot take an 'otherwise <value>' fallback — the success path yields no value for the fallback to stand in for; use 'otherwise ignore', an 'otherwise 'block' … end', or a single-statement 'otherwise return'/'throw''`
- `type mismatch: 'try propagates '{propagated}' but enclosing function throws '{enclosing}' — add 'otherwise' to convert'`
- `type mismatch: 'throw of '{errorType}' but the enclosing function declares no 'throws' — the error flag has nowhere to be published and would be silently dropped, the throw path handing back the primary register's 0 as a real answer; declare 'throws {errorType}', or handle it here with a 'try … otherwise''`
- `type mismatch: 'throw of '{errorType}' but the enclosing function throws '{enclosing}' — the caller decodes the error flag against '{enclosing}', so one enum's ordinals would be read as another's tags, and a payload-carrying union arriving where a scalar is expected leaks its box; throw a '{enclosing}' case, or declare 'throws {errorType}''`
- `type mismatch: ''{callee}' does not return a value'`

### E3061 — `semanticDuplicateTypeAlias`

A typealias is declared twice for one type, in its body or in the extensions of one module, or in its body and an extension.

The compiler reports it as:

- `Duplicate typealias '{name}': '{qualified}' is already declared {declaredBy}`
- `Duplicate typealias '{name}'`

### E3064 — `semanticDiscardedPureResult`

The result of a call of a function that has no effect is discarded, by a bare call statement, by '\_ =' or by the '\_' of 'if let \_ = try': the call does nothing. Delete the call, or use its result.

A lint rule: `maxon lint`, `maxon spec-test` and the language server report it, and `build`, `check` and `fix` leave it out.

The compiler reports it as:

- `result of pure function '{subject}' must be used`

### E3065 — `semanticDiscardedImpureResult`

The result of a call of a function that has an effect is dropped by a bare call statement. Use the result, or discard it explicitly with '\_ = f()'.

A lint rule: `maxon lint`, `maxon spec-test` and the language server report it, and `build`, `check` and `fix` leave it out.

The compiler reports it as:

- `result of '{subject}' is not used (use '_ = expr' to discard)`

### E3066 — `semanticEnumNotComparable`

A union is compared with '==' or '!='.

The compiler reports it as:

- `cannot compare union values using '{op}', use 'match' instead`

### E3067 — `semanticSelfAssignment`

A discard '\_ = e' whose value already exists, a name, a field, an element or a value made of them, with no call, send, await or panic in it, and no interpolation whose 'toString' takes 'mutates self': it does nothing, and it ends no owned value, which lives on until its scope ends. maxon's self-assignment half of the code is not checked.

### E3071 — `semanticUnreachableCode`

A statement follows a 'return', 'throw', 'break', 'continue' or 'panic' in its block, so it never runs.

The compiler reports it as:

- `unreachable code after '{terminator}'`

### E3072 — `semanticBuiltinTypeConstruction`

A literal writes a type of the raw surface, which only its own factories make, inside the library tiers.

The compiler reports it as:

- `'{typeName}' is a compiler builtin type and cannot be constructed directly`

### E3075 — `matchQualifiedCaseName`

A match arm names a case of an enum or union with its type's name, which the subject already gives.

The compiler reports it as:

- `use '{bare}' instead of '{qualified}' in match`

### E3076 — `semanticConstructorRestriction`

A struct literal is written outside the methods of its type.

The compiler reports it as:

- `type '{typeName}' can only be constructed from within its own methods; use a static factory method instead`

### E3082 — `semanticEmptyBlock`

A block other than a function body holds no statement.

The compiler reports it as:

- `empty block: '{label}'`

### E3084 — `tryBlockBindingNotMatched`

The handler of a try block names the error but never matches on it.

The compiler reports it as:

- `otherwise block must contain a match on the error binding '{bindingName}'`

### E3086 — `semanticFieldNotInitialized`

A struct literal omits a field that has no default.

The compiler reports it as:

- `Field '{field}' of type '{typeName}' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)`
- `field{plural} {fields} of type '{typeName}' {verb} not definitely assigned: the 'self.{firstField} = ...' assignment does not reach this {literal} literal on all control-flow paths`
- `field '{fieldName}' of '{typeName}' is not initialized by this literal, and it has no default value`

### E3091 — `semanticTypeResolutionCycle`

A typealias refers back to itself through the aliases it implements, an interface through the interfaces it extends, or the error of the await of a message through the await errors its handler and theirs throw. Break the chain: for an await error, make one handler throw an enum of its own.

The compiler reports it as:

- `typealias '{aliasName}' forms a type cycle: the alias it implements refers back to '{aliasName}'`

### E3092 — `semanticUnusedExportedSymbol`

An 'export' declaration is named by no file outside its directory, nor by the signature or fields of a declaration that is used from outside it. Remove 'export', or use it from outside the directory.

A lint rule: `maxon lint`, `maxon spec-test` and the language server report it, and `build`, `check` and `fix` leave it out.

The compiler reports it as:

- `exported {noun} '{name}' is never referenced outside its declaring directory`

### E3098 — `promiseStorageMismatch`

A promise is stored, passed or returned where a promise of another result or error is expected.

The compiler reports it as:

- `a promise of {held} cannot be stored in '{slot}', which holds {claim}`

### E3100 — `promiseAlreadyAwaited`

A promise started outside a loop is awaited inside it, which would await it again on the next iteration.

The compiler reports it as:

- `this promise has already been awaited: 'await' is linear — a promise is awaited exactly once, because the awaited thunk hands its result over and a second await would release it twice`

### E3101 — `throwingFunctionAsValue`

A function that throws is used as a value, which no function type can hold.

The compiler reports it as:

- `Cannot use throwing function '{name}' as a value: it throws '{errorType}', and a function type cannot express 'throws'. Wrap the call in a non-throwing function that handles the error with 'try'.`

### E3102 — `useAfterMove`

A name is read after its value was moved out of it.

The compiler reports it as:

- `use of moved value '{name}': its ownership moved to {into}`
- `use of moved value '{name}': its ownership moved to another binding at an earlier bind or assignment`
- `use of moved value '{name}': it was moved in an earlier iteration of this loop`
- `use of moved value '{name}': it is lent to the coroutine of the 'async' call at {line}:{column} until that promise is awaited or cancelled`
- `'{name}' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once`

### E3103 — `semanticDivisionByZero`

A division or 'mod' has a constant zero divisor.

The compiler reports it as:

- `division by zero: the divisor of '{op}' is always 0`

### E3104 — `targetUnsupportedConstruct`

A module outside the library names a type of the library that the target's system does not have yet: TcpClient, TcpListener or \_\_ManagedSocket on x64-windows. In the runtime, a call of a \_\_Raw intrinsic that only some systems lower is refused in a program built for another: \_\_Raw.syscall1 for macOS or Windows, \_\_Raw.callImport1 or \_\_Raw.callHost1 for Linux, \_\_Raw.processStartAddress for Windows. The message names the systems that have it; keep the call in the `#if os(...)` arm of those systems. The runtime compiled for wasm32-wasi is not refused: its shared files keep arms of other systems, and a call there that the system does not lower is a trap where the program reaches it. A program built for a target whose runtime has no implementation of a runtime entry (the missing column of maxon-bin/ir/runtime\_entries.tsv: the files, directories, sockets, standard input, processes and scheduler of wasm32-wasi) is refused at each call of its own that lowers to the entry, whether or not main reaches it: a built-in call, an `async` start, a `spawn`, a message send, or a call of a function of the library that reaches one, however many calls down. The message names what is called as the program writes it and the entry by its symbol in the runtime, as `'Process.id' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation`; call it only in an `#if` arm of a target that has it. A subprocess on wasm32-wasi is refused so, where an earlier release gave it E3074.

### E3106 — `semanticArrayResizeManagedElement`

An array is created with zeroed elements of a type that has no zero value.

### E3107 — `semanticDuplicateTestName`

Two tests of a module have names that compile to one symbol.

The compiler reports it as:

- `duplicate test name: '{first}' and '{second}' both compile to '{symbol}'`

### E3110 — `semanticBufferByteAccessManagedElement`

A buffer's bytes are read at an element that holds an address, a managed element.

The compiler reports it as:

- `'managed.{member}' cannot address the bytes of an element of '{elementType}': a managed element is stored as a POINTER, so those bytes are a heap ADDRESS, not data — reading them discloses one and writing them corrupts it. Raw byte access is for a buffer of trivial elements`

### E3113 — `throwsTypeNotAnErrorEnum`

A 'throws' clause names something other than an enum or a union.

The compiler reports it as:

- `'throws {declared}' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws`
- `'throws {declared}' names no declared enum or union. A caught error is decoded off the DECLARED clause, so the clause has to name the type whose cases it decodes into`

### E3114 — `semanticAmbiguousWitnessDispatch`

A call through a type parameter, an interface value or an interface handle, or the name of the error of a send through an interface, reaches a requirement that two of the interfaces it goes through declare: rename one of them.

### E3116 — `semanticStaticRequirementNotDispatchable`

A static requirement of an interface is called through a type parameter, which has no receiver to dispatch on.

The compiler reports it as:

- `'{requirement}' is a 'static' requirement, and a 'static' member has no receiver to dispatch on — so {reacher} cannot reach it. Call a 'static' member on a concrete type`

### E3120 — `associatedTypeReturnNotMachineWord`

A call through a value of a bare interface, or a send through the handle of one, runs a requirement whose signature names an associated type that the value or the handle does not say the type of, or a method that an extension of the interface adds, whose instance is made at the associated types: declare it at the binding, `Sink with Amount` or `Sink.handle with Amount`.

### E3124 — `ifTryDiscardsResult`

A bare 'if try' tests a call that returns a value, which it would discard: bind the result with 'if let name = try ...', or write 'if let \_ = try ...' to discard it.

The compiler reports it as:

- `'if try' discards the result of '{callee}': only a call that returns nothing may be tested bare — bind the result with 'if let name = try ...', or discard it with 'if let _ = try ...'`

### E3126 — `heldAssociatedTypeBindingNotConforming`

A value is widened to an interface instance that holds an associated type at an interface which the type its conformance binds there does not implement.

### E3127 — `existentialWideningBindingDisagreement`

A value is put in an interface instance whose associated type is bound otherwise than the conformance of its type binds it.

### E3129 — `matchArmPayloadBindingConflict`

An arm that binds a payload covers more than one case, so on another case's path the arm would read a value no pattern bound.

### E3130 — `semanticGrantedConformanceMemberMismatch`

A method that a payload-free enum declares under the name of a requirement of Hashable or Equatable, which it implements without saying so, does not meet the requirement.

The compiler reports it as:

- `'enum {enumName}' conforms to '{protocol}' automatically — an enum without associated values is 'Hashable' and 'Equatable' with no 'implements' clause — and its '{method}' {why}, which does not implement {expected}. That member is what a 'Map'/'Set' keyed by '{enumName}' hashes and compares through, so it must implement the requirement; rename it if it means something else`

### E3131 — `castTargetIsAContainer`

A cast to an instance of a generic that the value's type does not retag to: the elements have a layout of their own.

The compiler reports it as:

- `Cannot cast to '{target}': a container's elements have a storage layout of their own, so '{source}' cannot be retagged as one — build the container with the element type you need, or convert it element by element`

### E3133 — `semanticWhereConstraintBindingDisagreement`

A type argument implements its bound's interface, but binds an associated type to another type than the bound names.

The compiler reports it as:

- `'{baseName}' constrains type parameter '{param}' to '{claimed}', but '{argName}' binds '{interfaceName}'s associated type '{associated}' to '{supplied}' — a 'where' constraint's binding is what types every dispatch through that parameter inside the shared body, which is compiled ONCE, so a conformer binding it otherwise would have its bits read as the claimed type. Bind the constraint to what the conformer declares, or supply an argument whose conformance binds what the constraint states`

### E3134 — `semanticServiceNotASpawnTarget`

A spawn names no static factory of a type that returns the type, or of a type that is not a service.

### E3136 — `semanticServiceNotAMessage`

A call through a service handle names no export or public instance method of the service's type.

### E3140 — `semanticServiceReplyNotCarriable`

A message replies with or throws what cannot cross back to the sender; the error of a message of a generic service is judged at each spawn, at the instance it starts.

### E3141 — `semanticPromiseCannotBeBorrowed`

A promise is lent where it would have to be taken: an async call or an await that only borrows it. Or a closure would own a promise, which only the green thread that started the coroutine may end, or the state of a service, which stays with its service, or a value that holds one: copy the fields the closure reads into locals before it, or pass the value to its call as an argument.

### E3142 — `semanticPromiseAlreadyConsumed`

A promise is used after an await consumed it.

The compiler reports it as:

- `this promise was already consumed by an earlier '{door}': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh 'async' spawn to use the name again`

### E3144 — `semanticUnknownPayloadName`

A union case's construction names a payload the case does not carry.

The compiler reports it as:

- `case '{caseName}' of 'union {unionName}' has no payload named '{payloadName}'`

### E3148 — `semanticIllegalBitWidth`

A bits(n) typealias has a width the language does not have.

The compiler reports it as:

- `'bits({width})' is not a legal width: bits(n) takes 1, 2, 4, 8, 16, 32 or 64 — the widths a slot or a sub-byte packed field can hold`

### E3149 — `defineNoSuchConstant`

A --define names no top-level constant of the program's own modules.

The compiler reports it as:

- `--define named '{name}', which no file declares as a top-level constant. Nothing was overridden.`

### E3150 — `defineAmbiguous`

A --define names more than one top-level constant of the program.

The compiler reports it as:

- `--define '{name}' matches {count} declarations and cannot choose between them: {list}. {remedy}`

### E3151 — `defineNotAStringLiteral`

A --define names a top-level constant whose initializer is not a plain string literal.

The compiler reports it as:

- `--define '{name}' names a constant at {place} whose initializer is not a plain string literal. Only a written-out default can be replaced.`

### E3152 — `rawIntrinsicOutsideRuntimeTier`

A source file outside the runtime calls a \_\_Raw intrinsic.

The compiler reports it as:

- `call to '{callee}' from outside the runtime source tier: '__Raw' names a raw runtime intrinsic, callable only from a source file under runtime/`

### E3155 — `reservedNameAsFunctionValue`

A name with the compiler's reserved '\_\_' prefix that names no intrinsic is used as a value.

The compiler reports it as:

- `reference to undefined function '{name}': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists`

### E3162 — `bareGenericSubjectUnbound`

A generic's code runs where nothing gives its type parameter a type, and it needs that type's size, its conformance or its identity. Name an instance with a typealias that gives the parameter a type argument.

### E3167 — `semanticSignatureTypeLessVisibleThanDeclaration`

A declaration's signature names a type less visible than the declaration.

The compiler reports it as:

- `{tier} {noun} '{name}' names {typeTier} {typeNoun} '{typeName}' {position}`

### E3171 — `registryValueNotShareable`

A frozen value, which every thread may read, holds what cannot cross between threads.

### E3177 — `interfaceHandleImplementersDisagree`

A service's handle becomes an interface handle while one of its messages takes, gives or fails with other than what the interface's requirement declares. A message that takes a value that cannot be dropped where the requirement's send gives nothing back is one, of a generic service at the instance of the handle.

### E3178 — `aliasImplementsRangeDoesNotFit`

A typealias implements one whose range does not hold its own, or that is over another primitive or signedness.

The compiler reports it as:

- `typealias '{aliasName}' does not fit the alias it implements: its range is not inside the range of '{parentName}'`
- `typealias '{aliasName}' does not fit the alias it implements: it is {own} and '{parentName}' is {parents}`

### E3179 — `genericTypeParameterNotInferable`

A type parameter of a generic function is fixed by no argument and not by where the result goes, or the conformances a module sees bind it two ways and neither chooses.

The compiler reports it as:

- `type parameter '{param}' of '{callee}' cannot be inferred: no parameter is declared '{param}'. Declare a parameter whose type is '{param}', so that a call can infer it from its argument`

### E3180 — `genericArgumentsHaveNoCommonType`

The arguments of a generic call give one type parameter types that share no alias they both implement.

The compiler reports it as:

- `the arguments of '{callee}' give type parameter '{param}' no one type: '{first}' and '{second}' share no alias they both implement`

### E3182 — `namespaceDirectoryNotNameable`

A directory of the program cannot be spelled as a module name.

### E3184 — `genericTypeGrowsWithoutBound`

A field of a generic type, a payload of a generic union, or a parameter of a message of a generic service through its request union or its send error, holds that type again over a larger type argument each time, so its instances never end; or a value is dropped whose type does so through what a promise gives, which the drop of the promise would drop. Declare it over the type's own parameters, or take each such value apart so that none is dropped.

The compiler reports it as:

- `{noun} '{member}' of generic type '{owner}' is declared '{declared}', which holds '{owner}' again over a type built from its own type parameters: instantiating it would nest without end. Declare the {noun} over the type's own parameters, or remove the recursion`

### E3185 — `rawSurfaceOutsideLibraryTier`

A source file outside the library tiers names a part of the raw surface or of the library tiers' machinery: a \_\_Builtins call, a .managed read, or a \_\_ManagedMemory type or a method of one. The library tiers are the stdlib/ and runtime/ the compiler compiles with, and the maxon-bin/ of the checkout that built the compiler (the runtime and library it found are that checkout's) or that pins it as its seed (the record \<executable\>.tag beside it names the release tools/scripts/seed-tag pins); a directory called maxon-bin anywhere else is ordinary. Use the public API the message names, or build the compiler's source with a compiler of its own checkout.

The compiler reports it as:

- `call to '{callee}' from outside the library tiers: '{owner}' names a raw runtime intrinsic, callable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — {replacement}`
- `'.{member}' read from outside the library tiers: {what} only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — {instead}`
- `'{typeName}' named outside the library tiers: {what} only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — {instead}`

### E3186 — `argumentOverlapsWrittenParameter`

A place is used while something else holds it: an argument handed to a written parameter overlaps another operand of the call; a place is changed or moved while a borrow of it lasts; or, in an arm of a match that binds a payload with `mutates`, the subject is used at all, a read included, since the arm may be changing it through the binding.

The compiler reports it as:

- `'{lender}' is lent to '{holder}', which is still used at line {line}, so '{lender}' cannot be changed or moved here; {advice}`
- `'{lender}' is lent to '{holder}', which is used again in the next iteration, at line {line}, so '{lender}' cannot be changed or moved here; {advice}`
- `'{lender}' is lent to '{holder}', and {why}, so '{lender}' cannot be changed or moved here; {advice}`

### E3187 — `comparisonMethodWritesItsParameter`

A method that the program calls with no call written takes something that such a call does not give it. A comparison operator passes both sides to be read, so its equals or compare neither writes nor takes its receiver or its operand. An interpolation never gives up the value it names, so its toString does not take its receiver as consumes, and it takes its format as no mutates, sets or lazy parameter. Remove the convention, or write the call, which is judged as any call is.

The compiler reports it as:

- `'{method}' writes its parameter '{param}', but a method behind the comparison operators may not modify its operand — '==', '!=', '<', '<=', '>' and '>=' pass it by value`
- `'{method}' writes its receiver, but a method behind the comparison operators may not modify its receiver — '==', '!=', '<', '<=', '>' and '>=' pass it by value`

### E3190 — `semanticServiceReplyDropped`

A message that replies is sent as a statement, so its reply is neither awaited, kept nor dropped on purpose.

### E3193 — `semanticInstanceMethodCalledWithoutReceiver`

An instance method is called by its type's name or, in a static method, by its bare name, with no value to call it on.

The compiler reports it as:

- `'{method}' is an instance method of '{owner}' and needs a receiver: call it on a value, such as 'value.{method}(...)', or make it 'static'`

### E3194 — `fixedArrayCreateLengthForm`

A fixed array's create takes a length its type does not need, or lacks one it does.

### E3195 — `arrayCreateWithoutCapacity`

An array's create is called with no count.

### E3197 — `semanticWriteThroughReadOnly`

A write or a consuming call goes through the contents of a frozen value: an assignment, a mutates or consumes argument or receiver, a for mutates, or a for over a frozen value whose createIterator, or whose own current or advance, takes its receiver as anything but let.

### E3210 — `semanticCapabilityConversionRefused`

A function value writes what it captured, which its function type does not allow.

The compiler reports it as:

- `'{method}' writes its parameter '{param}', but '{requirement}' does not declare it 'mutates'`
- `'{method}' writes its receiver, but '{requirement}' does not declare 'mutates self'`
- `function value for '{alias}' writes data it captured, but '{alias}' does not declare 'mutates captures'`

### E3212 — `semanticTiedPromiseRefused`

The promise of an async call that was lent the caller's data, or whose result holds a borrow or is a borrowed place, is used for more than an await in its scope, or an exit leaves it unawaited. A failure that no handler catches in a test's body ends the test and is no such exit. In the body of a parallel loop a failure ends its iteration alone, and what the iteration began is judged as in a function.

The compiler reports it as:

- `the promise of this 'async' call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data`
- `this exit leaves '{name}' neither awaited nor cancelled, and the coroutine of the 'async' call at {line}:{column} still holds the data it was given: {ends} before this exit`

### E3213 — `semanticPromiseDropped`

A promise is dropped without being awaited. A failure that no handler catches in a test's body ends the test and may leave one. In the body of a parallel loop a failure ends its iteration alone, and what the iteration began is judged as in a function.

The compiler reports it as:

- `this drops '{name}', which was never awaited, cancelled, stored or returned: {ends}, store it or return it`
- `this drops a promise that was never awaited, cancelled, stored or returned: {ends}, store it or return it`
- `a walk of '{name}.drain()' that ends early drops the promises it has not reached: walk it to its end, or take them out one at a time with '{name}.pop()', which may stop early and leaves the rest in '{name}'`
- `a walk of '{name}.drain()' that ends early drops '{element}', which was never awaited, cancelled, stored or returned, and the promises it has not reached: {ends} before the walk ends, and walk it to its end, or take them out one at a time with '{name}.pop()', which may stop early and leaves the rest in '{name}'`

### E3215 — `semanticRegionBoundRefused`

A type argument does not meet a `sendable` or `isolated` bound of its generic type's `where`, or a `where` other than a generic type's writes one. `sendable` takes a value (a scalar, `String`, `Character`, `cstring`, an enum, a record maxon packs in a word), a service handle, or `frozen with` data whose graph can be shared and is not `noncopyable`; `isolated` takes a value, a service handle or a `noncopyable` type; a type parameter meets either only where its own type's `where` declares that word. Give the argument the kind the bound takes, declare the word on the type parameter, or move the bound to a generic type's own `where`. An argument is refused where its instance is written, also when it is a typealias that a body, an extension or a conformance gives (`Pool with Digits.Items`).

### E3216 — `semanticServiceStateHoldsAPromise`

The state of a service holds a promise.

### E3217 — `semanticMessageNeedsACapability`

A message, a reply or a factory takes or gives what cannot cross into a service.

### E3218 — `semanticUnsignedNegation`

An unsigned value is negated.

The compiler reports it as:

- `unary '-' cannot negate a value of '{alias}': it holds 0 to u64.max, so the negation of any value above 0 is outside it. Write a deliberately wrapping negation over a 'bits(64)' typealias, or convert the value to a signed typealias first with 'as'`

### E3219 — `semanticUnusedUnexportedDeclaration`

An unexported top-level declaration that nothing live in its directory names, or a local 'let' or 'var' that nothing reads. The files of tests and, in the library, the spec cases and the tests of the library (`tests/library`) that a tier line stages in a module count as users. Delete it, or use it.

A lint rule: `maxon lint`, `maxon spec-test` and the language server report it, and `build`, `check` and `fix` leave it out.

The compiler reports it as:

- `unused {noun}: '{name}' is not exported and nothing live in its directory names it; delete it`
- `unused local: '{name}' is bound and nothing reads it; delete it, or discard its value with '_ = '`

### E3220 — `semanticModuleLetCallsAFunction`

The initializer of a constant calls a function.

### E3221 — `semanticHolderMayWait`

A message or a factory may wait on another party while it holds its service.

### E3222 — `semanticReplyDeferralRefused`

`reply.later()` is written where a message cannot defer its reply, a deferring message returns a value, throws or is called directly, or a Reply would leave the service code that holds it: through a function's result, an async call, a closure or an interface value.

### E3225 — `entryFunctionTakesParameters`

'main' declares parameters.

The compiler reports it as:

- `Function '{name}' must take no parameters`
- `Function '{name}' must take no parameters; every exported function of this file is a target or task, so give it no parameters, or remove '{word}' if it is a helper`

### E3900 — `moveOutOfBorrow`

A borrowed value is moved somewhere that would own it.

The compiler reports it as:

- `{copy} when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back`

### E3901 — `moveOutOfField`

A part of a value is moved out of a value that stays in use.

The compiler reports it as:

- `take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it`

### E3902 — `useBeforeInit`

A name is read before it has a value, or a closure in an initializer reads through a value the raw values of an enum or a union that have no type yet: read them in a function.

### E3903 — `setNotInitialized`

A 'sets' parameter is unnamed or is not given a value on every path.

### E3904 — `setArgument`

An argument for a 'sets' parameter already has a value.

### E3905 — `interfaceAsType`

An interface that cannot be the type of a value, since a requirement names Self or is static, names one.

### E3906 — `instantiationTooDeep`

A call needs an instance of a generic whose type arguments nest more than 16 levels deep: of a generic that calls itself with a larger type each time, or at a type written that deep. Pass the same type argument on or end the recursion, or nest the type less deeply.

### E3907 — `genericDeclaration`

A type parameter, bound or 'implements' clause is declared where it is not allowed.

### E3910 — `freezeScalar`

'freeze' is applied to a plain value that is copied freely.

The compiler reports it as:

- `'{name}' is a plain value, which is immutable already and copied freely, so there is nothing to freeze: freeze a record, a union, a String or a collection`

### E3911 — `shareTarget`

'share' or 'thaw' is given a value that is not frozen.

### E3916 — `unknownTypeParam`

A constraint names a type parameter its declaration does not have.

### E3918 — `notCopyable`

A value of a type that is not Copyable is copied.

### E3919 — `notDroppable`

A value of a type that is not Droppable is dropped without a destructor, or a promise whose result or error is not Droppable is dropped or assigned over as a part of a value that holds it, or discarded as a reply: await it and end the value it gives. A parameter's default that makes such a value is dropped by the call that leaves the argument out, unless the parameter is consumes. Such a promise in a local is E3213, and a cancel of one E3017, the bounds of cancel(). A value whose type holds a promise is not put in an interface value either, which crosses between threads with what it holds: keep it at its own type, or in generic code bind the type parameter to a type that holds none. A parallel loop throws the error of one iteration and drops those of the others, so an error of such a type does not leave its body: end it there with a handler of its own, or throw one that can be dropped. In a test's body, a failure that no handler catches, a bare call's, a try's or a throw's, ends the test and may leave such a value. In the body of a parallel loop a failure ends its iteration alone, and what the iteration began is judged as in a function; the iteration drops the error it fails with, so that error too is one that can be dropped.

### E3920 — `destructorMisuse`

A destructor is declared on a type that has nothing to end, or is passed 'self' where only another destructor may take it.

### E3921 — `capabilityMisuse`

An argument naming a type's capability is wrong for the type it is given.

### E3922 — `takeApartDestructible`

A value of a type with destructors is taken apart outside them.

### E3924 — `throws`

A function that takes a 'sets' parameter declares 'throws'.

### E3925 — `closureBorrow`

A function value that holds a borrow escapes it: it is stored, returned, consumed, copied or captured by something that may outlive the borrow.

### E3926 — `borrowedReturn`

A function that returns a borrowed place returns a place that is not rooted in one of its 'let' or 'mutates' parameters or 'self', or a value that it owns itself, or a 'mutates self' method lends a place to be changed that is not one there, one that lies in a 'let' field or in a frozen value, or one whose type is not the declared result's: declare the result with the place's type, declare the field 'var', or lend the place from a method without 'mutates self', which lends it to be read. A returned conditional or 'match' is judged branch by branch; one inside a 'try' that gives a value on a failure is refused, so write it outside the 'try' and give each branch that can fail a 'try' of its own. A 'let' bound to a borrowed result, a name that a 'let' destructuring declares, the variable of a 'for' and a 'var' bound to a borrowed result stand for what they are given, and a view for what it borrows; where the function lends no place to be changed, a view that borrows only what the caller lent and a scalar are returned. A view that borrows through a 'consumes' parameter, the view itself or one that a 'consumes' record or tuple holds, is refused (E3927 as an item of a returned tuple): take the parameter by 'let'. Any other local is the function's own, as are the variable of a 'for mutates' and any local of a method that lends to be changed: return the call itself, or the element by its index. A binding of a 'match' stands for a part of its subject, and one of 'match consumes' is the arm's own and is refused; a 'mutates self' method lends through a binding only where it is written 'mutates', and lends the payload itself only where its type names no type parameter and is held in place.

### E3927 — `borrowEscapes`

A value that holds a borrow, a buffer's cursor or a value of a type that holds one, escapes what it borrows: it is returned past it, stored where it may outlive it, captured, boxed, or given to a type parameter that stands only for types that hold none. A conformance that binds a type parameter of an interface to such a type is refused where it binds it, unless the interface's `where` bounds the parameter and a requirement, its own or one it inherits, returns it by value.

### E3928 — `libraryRootFile`

A source file lies in a directory of the standard library that holds modules below it, the root or a group, which hold modules only.

### E3929 — `mutatesBindingConsumed`

A binding of a 'match consumes' is written 'mutates'. The match takes its subject apart, so each payload an arm binds is already owned by the arm: write the name alone, and bind it to a 'var' to change it, or match without 'consumes' to change the payload where it lies.

### E3940 — `rawValueNotLiteral`

A raw value, or the literal that names a case, is a string with an interpolated value, which a case cannot hold.

### E3941 — `ambiguousConformance`

Two declarations that a module sees say one type implements one interface, or at two bindings of its associated types where the code names neither.

### E3942 — `ambiguousExtension`

A use of a member name sees competing declarations from different extensions of the same type. A call, a type name or a read can be ambiguous even when the extensions declare different kinds of member. Rename or remove one of the competing declarations.

### E3943 — `lentToCoroutine`

A place that an async call lent its coroutine to read is changed or moved before the promise is awaited (docs/DIFFERENCES.md, "Where it differs from Maxon").

### E3944 — `needlessTry`

A 'try', a 'try' block or an 'if try' covers nothing that can fail: an operation the range analysis proves cannot, an access it proves inside its collection, or a call of a function that does not throw (docs/DIFFERENCES.md, "Where it differs from Maxon"). A conversion to a type whose range depends on the target (ExitCode) can fail when it can on any target.

### E3945 — `loopInvariant`

A while loop's invariant, after 'requires', is not a conjunction of comparisons of integer places, counts and constants, or the range analysis cannot prove it where the loop is entered, at the end of its body or at a 'continue' (docs/DIFFERENCES.md, "Where it differs from Maxon").

### E3946 — `policyMisplaced`

An '@policy' annotation stands before a function that is no export or public instance method of a service, the only function a send runs.

### E3947 — `policyNotAPolicy`

The type an '@policy' annotation names does not implement OverloadPolicy.

### E3948 — `policyWithReply`

A message that has a reply names a policy that throws messages away unanswered or replaces them: Latest, DropNewest or another CoalescingPolicy.

### E3949 — `policyStateNotHeld`

An '@policy' annotation names a SheddingPolicy type that has fields: the state its shed changes is a field of the service, named by '@policy self.field'.

### E3950 — `policyReadsOtherMessages`

The policy an '@policy' annotation names reads the message union of another type than the one whose message it names: a policy is lent the messages of its own service.

### E3951 — `policyCoalescesAndSheds`

The policy an '@policy' annotation names is both a CoalescingPolicy and a SheddingPolicy: a message of a coalescing kind waits in its kind's pending word, which a later send replaces, so a view cannot lend it to shed.

### E3952 — `stopNowUndeclared`

A stopNow() stops a service whose type does not implement StopsNow, or goes through the handle of an interface that does not extend it, so the senders' awaits are not told they may fail with serviceStopped.

### E3953 — `selfHandleOffMessage`

'self.handle', a handler's handle to its own service, is written outside a message of a type: off a message no service runs.

### E3954 — `postedMessageOfOtherType`

The message h.post(m) makes for a service is not a value of that service's own message union, or names a service with none.

### E3955 — `postedKindReplies`

The kind of a message the runtime posts returns or throws, and nobody awaits a posted message.

### E3956 — `serviceStateNotEnded`

The state of a service holds a value that cannot be dropped, and its type does not implement Ends, whose finish would end it when the service stops.

### E3957 — `policyFedFromOutside`

A message kind that the handler of a kind the runtime posts sends, by its body, a function it calls or a default, constant or raw value it reads, names no overload policy: a source that cannot be slowed feeds it.

### E3960 — `parallelSource`

A parallel loop walks what it cannot split among processors: anything but a range of integers, an Array, or an Array's enumerated() (docs/DIFFERENCES.md, "Where it differs from Maxon").

### E3961 — `parallelJump`

A break, continue or return in a parallel loop's body leaves the loop or a loop around it, which has no meaning when its iterations run at once on several processors.

### E3962 — `parallelWrite`

A parallel loop's body changes or moves what it did not declare, or names the array whose elements it lends to its iterations: an iteration writes only its own element and what it declares.

### E3963 — `parallelCapture`

A value crosses between the code around a parallel loop and an iteration, which runs on another thread, and its type may not: a variable the body reads, an element of the array the loop walks, or the error of a failure that leaves the body and that a handler naming it or the function's caller takes, that is or may hold a promise or an OS handle (a pin, a trace, an open file), or, for an error, the owner or the state of a service. In generic code each instance is checked. Read what crosses into a value before the loop, or handle the failure in the body. An error that a 'try' block whose handler names none drops, or a test, may hold a promise.

### E3964 — `ambiguousQualifier`

A type written after a module's name, `url.URL.parse(s)`, is also a member of the type of a local or a parameter of the module's name, so the name could mean either.

### E3965 — `vectorHeld`

The runtime's 128-bit or 256-bit vector is a field, a union's payload, an element, a type argument, or a parameter or the result of a function type or a closure, which no convention passes and no layout holds: keep the vector in a local, or take it as a parameter or give it as the result of a function, which each of its calls copies.

### E3966 — `linearParamLent`

A parameter of a message or a factory takes a value that cannot be dropped as a let, which lends it, where a message's values move into the service and a lent one could not be ended by it: it is declared consumes. A generic service's is told at the spawn of the instance whose type argument makes it one, or at a send of a message that only the sender's module gives the instance.

### E3967 — `linearKindPolicy`

A message kind with a parameter that cannot be dropped names an overload policy that drops a message: only Keep, or none, hands the value to its handler. A generic service's is told at the spawn of the instance whose type argument makes it one, or at a send of a message that only the sender's module gives the instance, where `where T implements Droppable` on the message makes it no message of that instance.

### E3968 — `linearPosted`

The kind of a message the runtime posts takes a value that cannot be dropped, at the instance of the handle it is posted to: a posted message that is cancelled, or fires after its service has ended, is dropped unhandled.

### E3969 — `linearStopsNow`

A service that implements StopsNow has a message kind with a parameter that cannot be dropped: stopNow drops the queued messages unhandled, and with them the value. A generic service's is told at the spawn of the instance whose type argument makes it one, or at a send of a message that only the sender's module gives the instance, where `where T implements Droppable` on the message makes it no message of that instance.

### E3970 — `ambiguousLibraryModule`

A qualified name in the standard library starts with the last name of a module path (`chacha` for `crypto.chacha`) that two modules of the library have: the whole path says which is meant (docs/COMPILER.md, "Modules").

### E3971 — `fromInterpolated`

A string literal that a type is written from (`Type from` a literal) interpolates a value: the literal door takes text the source states, which init assumes valid.

### E3972 — `serviceFactoryCalled`

A state of a service, a value of a `service` type, is made by the service's factory alone, a static function of the `service` that returns it, which a spawn alone calls, and held by its service alone: a record literal of the type outside the body of a factory that returns that very type, type arguments included (a `static let` of it among them), a call of a factory through any door but a spawn, and a state that holds a state are refused. Build the value in the factory, or keep what the code needs in a `type`.

### E3973 — `serviceReservedName`

A service declares a method named wait, shutdown or stopNow, the ends of its owner, or a message named as another built-in method of every handle: stopped, notifyStopped, isStopRequested, post or mostQueued. A call through the owner or a handle finds the built-in method, never the service's own. Rename the method.

### E3974 — `requiresMisplaced`

A 'requires' line stands anywhere but before every other statement of a function's own body, where it states a precondition of the function (docs/DIFFERENCES.md, "Where it differs from Maxon").

### E3975 — `requiresForm`

A function's 'requires' line is not a conjunction of comparisons of its integer parameters, their integer fields and counts, and integer constants, each side one of them moved by a constant or not.

### E3976 — `requiresUnproven`

A call of a function that states a precondition with 'requires', or a case of a service's message union whose message inherits one from a requirement it meets, does not prove a comparison of it from what the range analysis knows of the arguments where the call or the case is made. Establish it there, with an 'if' that tests it or a 'requires' of the calling function.

### E3977 — `requiresRestated`

A method that meets an interface's requirement states 'requires' lines of its own, or has preconditions other than the requirement's. It has exactly the requirement's, its 'requires' lines and the ties of its key parameters alike, which every caller through the interface proves, and may add none. A method that meets several requirements needs the same preconditions on each, as does one whose preconditions another module or an extension of an interface published without the requirement. Two preconditions are the same where they compare the values at the same places of a call, the receiver or a parameter by its place and not its name, with the same constants. State the precondition on the requirement, give each requirement the same ones or rename one, declare the conformance where the method is declared, or test the condition in the method.

### E3978 — `requiresUse`

A function that states a precondition with 'requires' is used where no call of it proves the precondition: as a function value, or called with no call syntax where a line names a value the call's site supplies and no code names, the cursor that 'createIterator' makes for a for; or a message of a service states 'requires' lines of its own, where it has only those of a requirement it meets. Walk the cursor with a while that calls 'createIterator', 'current' and 'advance' by name, or drop the line and test the condition in the method; a message tests its condition and throws, or states it on a method it calls.

### E3979 — `levelMarkerMisplaced`

The marker \_\_Raw.avx2Level(), which puts a function at level avx2, is anywhere but the first statement of the own body of a function that is no method, message or generic (after its 'requires' lines): a caller reads the level from the declaration.

### E3980 — `levelCall`

A function at level avx2, whose code runs only on a processor with AVX2, BMI1 and BMI2, is called from a function below that level, outside the then-branch of an 'if' on \_\_Builtins.cpuHasAvx2() written as the condition itself.

### E3981 — `levelValue`

A function at level avx2 is named as a function value, whose calls no guard on the processor covers: it is called directly, inside the then-branch of an 'if' on \_\_Builtins.cpuHasAvx2(), or from a function at level avx2.

### E3982 — `levelVector`

A 256-bit vector operation (\_\_Raw.vector256...), whose instructions fault on a processor without AVX2, is in a function that is not at level avx2: the function's first statement is the marker \_\_Raw.avx2Level(). A value of the type does not give the level; the operation does.

### E3983 — `lazyArgumentChanges`

An argument of a lazy parameter moves, consumes or changes a place of the caller, which it may not since it runs only where the callee reads the parameter, or reads a place that another argument of the call changes.

### E3984 — `lazyArgumentForm`

An argument of a lazy parameter holds a try, an await or a closure, which the expression that runs inside the callee does not take.

### E3985 — `lazyReadTwice`

A lazy parameter is read a second time on a path, which would run the caller's argument again.

### E3986 — `notExpanded`

A function that is copied into each of its calls, because it has a lazy parameter or the runtime's vector as a parameter or its result, is used where no call of it can be copied (a function value, the address of its code, a message of a service, an async call), or a lazy parameter is lent by a borrowed result or read by a precondition.

### E3987 — `expansionRecursion`

A function that is copied into each of its calls, because it has a lazy parameter or the runtime's vector as a parameter or its result, calls itself, directly or through other such functions, so copying its calls would never end.

### E3988 — `expandedRequirement`

A requirement of an interface, or a method that meets one, has a lazy parameter or the runtime's vector as a parameter or its result, which makes a function copied into each of its calls, and a call through the interface has no body to copy.

### E3989 — `logWriterSignature`

The writer of a custom log sink (\_\_LogSink with W) is not a record that declares exactly function write(mutates self, bytes ByteArray), throwing nothing, which the sink's write calls under its lock.

### E3990 — `mutatesLoopSource`

A `for mutates` walks what it cannot lend writably: anything but an Array (or its enumerated()) that is a place the function may change, or one a call lends to be changed; a range, a view, a String, a cursor, a table's keys and a drain lend no element to change (docs/DIFFERENCES.md, "Where it differs from Maxon").

### E3991 — `tryCoversTwoErrors`

A 'try' expression or an 'if try' covers failures of two error types, such as a call's error and a cast's or an operation's range, so its one handler would answer both. Handle one of them in a try of its own: give it its own 'try … otherwise', or put a 'throw' in a try block of its own. A 'try' block whose handler names no error takes every error.

The compiler reports it as:

- `{first} and {second}, but a 'try' handles one error type: {remedy}{drop}`

### E3992 — `constantOperand`

An operand of a \_\_Raw intrinsic that the machine takes as an immediate, or the frame as a size, is not a constant inside the bounds of its intrinsic: a lane, a shift, an order, a mask, a selection, a register of cpuid, or the bytes of \_\_Raw.frameBuffer. It must be a literal, the name of a constant, or arithmetic over them, folded as a module's let is: a parameter or a local is no constant, even where it holds one value, and a constant past a bound or outside the values listed is refused. The message names the bounds; write the value as a constant inside them.

### E3993 — `hostImport`

A `__Raw.callImport` names a function that the target does not import or passes the wrong number of words. Use a supported function from kernel32 on Windows, libSystem on macOS or the WASI 0.2.6 interfaces on wasm32-wasi, or report the missing import. For a variadic macOS function, pass at least the number of fixed words shown in the diagnostic. For a WebAssembly component function, pass exactly the number its signature requires. In the runtime compiled for wasm32-wasi, a call to an unlisted function traps when reached.

### E3994 — `extensionAddsDeclaredPart`

An `extension` adds what the compiler reads from a type's own declaration alone: to a service, a message (an exported or public instance method with no type parameters of its own), a static factory (a static function that returns the service) or a `finish` (any instance method of that name); to any type, a conformance to an interface of the library's `services` module (Ends, StopsNow, OverloadPolicy, CoalescingPolicy, SheddingPolicy) or to an interface that extends one, or a method that meets a requirement of such an interface that the type's declaration implements (a policy's `admit` or `shed`, a `finish`); and an extension of such an interface, which adds its methods to every type that implements it, may not add a method that meets one of its requirements. A service's messages are a wire format its declaration owns, its factories are the ways it starts and its `finish` is how it ends; whether it stops at once, how it ends and how a policy treats a message are read from the declaration too, and the compiler runs those methods whatever the code that uses the type sees, so every rule that holds them (E3221, E3217, E3956, E3972, E3947 and the rest) reads the declaration alone, and an extension, in the type's module or another, adds none of them: a requirement of such an interface is met by a method of the type's declaration alone, and a type whose declaration lacks it is E3016 whatever its extensions or those of its interfaces add. Declare the message, the factory, the `finish`, the `admit` or the `shed` in the declaration itself (for an extension of an interface, in the declaration of each type that implements it), and write the `implements` there. An extension may add a method that is not exported, a static function that returns another type, a typealias, a method with type parameters of its own, and a conformance to any other interface.

### E3995 — `interfaceAtTwoBindings`

An interface's `extends`, the conformances of a type that a module sees, or the bounds of a type parameter reach one interface at two bindings of its associated types: a type implements an interface once, at one binding. Bind the interface alike on every path that reaches it, or reach it by one path: extend or implement only one of the interfaces, or drop one of the bounds.

### E3996 — `cursorTaken`

A `for` walks a cursor whose `current()` or `advance()` takes its receiver (`consumes self` or `destructs self`): the loop calls both on its one cursor at every pass, `current()` and then `advance()`, so a call that takes the cursor leaves the next call none. Declare `current()` with no receiver convention, so that it reads the cursor, and `advance(mutates self)`, so that it moves the cursor on in place.

### E3997 — `positionalMember`

A member written as a position, `x.0`, is read of a value that is not a tuple with that element: a type parameter (which names no elements, so the function cannot read them whatever tuple it is later handed), a record, a number, or a place past the last element of a tuple. A tuple's element is read by its position only where the value's own type is the tuple, so declare the parameter or the binding with the tuple type, `x (A, B)`; a field is read by its name.

### E3998 — `endsNotService`

A type that is no service implements `Ends`, or an interface that extends it, in its declaration or through an extension: `finish` is called once a service has stopped, and by nothing else, so the conformance would never run it. Declare a `service` where the value is the state of one. Where a value of a `type` or a `union` has something to end, remove the conformance and declare a destructor, a method with `destructs self`, one of which has to be called on each value, since nothing runs when a value dies. A generic bound `T implements Ends`, which a service's state meets, and an interface that extends `Ends` are no conformance of a type and stay.

### E3999 — `entryLeavesKey`

A runtime entry can leave key material behind: the function of an entry that maxon-bin/ir/runtime\_entries.tsv says wipes has a way back to its caller that does not end with the stack wipe of its own depth and floor, or keeps something in its own frame (a vector, a slot, a frame area or buffer, a load or a store); or the function of an entry reaches one of the processor's cipher or hash instructions, or the crypto routines' refusal of a wrong size, and the table has neither a wipes nor an unwiped row of it. Only the runtime's source, or a test of the runtime, meets it: end every return, and the end of the body, with \_\_Raw.wipeStack(\_\_Raw.calleeStackDepth(), floor: stackFloor()), let the entry only compute in registers, call functions and wipe, or give the entry its row.

## IR (E4xxx)

### E4006 — `invalidFieldAccess`

A member is used that its type does not have: allCases on a union, a method of a conditional extension on a value whose type arguments do not meet its 'where', or a typealias or a static let of one that needs the 'where', named at such type arguments.

The compiler reports it as:

- `allCases is not available on unions`
- `Type '{typeName}' has no field named '{methodName}' ('{methodName}' is available as a conditional extension {clause}, but '{bindingName}' does not implement '{interfaceName}')`
- `Type '{typeName}' has no method named '{method}'`

### E4014 — `irTypeCycle`

No value of a type can exist: making one needs another of it first, directly or through other types. Hold it in a union that has a case without it, as `Option` does, or in an `Array`.

The compiler reports it as:

- `no value of '{name}' can exist: making one needs another first (via {path}); hold it in a union that has a case without it, or in an Array`

## Back end (E5xxx)

### E5001 — `registerPressure`

A loop holds more values at once than the target has registers of their class, so a load or store would land in its work. It counts what the loop needs in registers at one point where the program does work: what it carries from one round to the next, what it reads from outside, and what it has computed and has yet to use. It does not count what is in memory whatever the program does: a value held across a call past the registers the call keeps, and an argument that the call passes on the stack, while it only waits for the call (computing and storing such an argument still takes a register, for one argument at a time). Nor does it count a value where it is only stored, reloaded or passed from one round to the next, so an outer loop may carry more values round its inner loops than there are registers, while its own code does not work with too many of them at once. Make the loop hold fewer of the others, for example by keeping them in an array that the loop indexes.

The compiler reports it as:

- `the loop at {place} needs {over} more register(s) than are available: {held} values must be held in {class} registers at once inside this loop, but {target} has only {available}; remove at least {over} of them from the loop, for example by holding them in an array that the loop indexes`

### E5900 — `vectorAcrossCall`

A vector of the runtime's source, of 128 bits or of 256, is held across a call, which keeps no vector: the switch of a green thread keeps half of each vector register on arm64, and a call on x64 keeps at most the low 128 bits of one.

### E5901 — `wideVectorTarget`

A function that holds a 256-bit vector (x64's AVX2) is compiled for arm64, which has no register for one: the runtime's source writes such a routine only under \#if arch(x64).

The compiler reports it as:

- `'{name}' holds a 256-bit vector, which arm64 has no register for: write the routine under '#if arch(x64)' and give arm64 the 128-bit one, or none`

## Output (E6xxx)

### E6002 — `binaryOutputNotReplaceable`

A compiled executable, or a file a build delivers beside it (its debug info or its symbol map), could not be put at its output path: the system refused to make the staging directory beside the output or to open the lock in it that every build of the output holds, to write the new files there, to move an earlier file aside or to rename a new one into place. The output and the files beside it are left as they were, or, where putting them back was refused too, the message names where the earlier and the new files are. Make the output's directory writable, or remove what stands in the way (a directory at the output's path, a file where the staging directory goes, or a directory where its lock goes), and build again.

The compiler reports it as:

- `could not replace the build output at {output}: {step} was refused ({reason}), so the output and the files beside it are as they were`
- `could not replace the build output at {output}: {step} was refused ({reason}), and putting the earlier files back was refused too ({putBack}). The earlier files are at {earlier} and the new ones at {fresh}: move each to its place by hand`

## Internal (E9xxx)

### E9000 — `unsupported`

A construct the compiler does not support yet.
