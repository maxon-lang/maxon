# Maxon Language: BNF Syntax Reference

The syntax of Maxon. What a program means, and the rules the compiler checks beyond syntax, are in the
[language reference](LANGUAGE_REFERENCE.md). The grammar the parser is built from is `maxon-bin/syntax/Maxon.g4`.

## Notation

| Notation | Meaning |
|----------|---------|
| `'word'` | literal text |
| `Name` | a token (see [Lexical Grammar](#lexical-grammar)) |
| `rule` | a rule of this page |
| `a b` | `a`, then `b` |
| `a \| b` | `a` or `b` |
| `[ a ]` | `a`, or nothing |
| `{ a }` | `a`, any number of times |
| `( a )` | grouping |
| `NEWLINE` | the end of a line |
| `INDENT` `DEDENT` | the start and end of an indented run of lines |

`{ x }+` is `x` one or more times. Text after `(*` is a comment.

## Lexical Grammar

### Layout

- A newline ends a line, except inside an open `(`, `[` or `{`. The lines of a `match` or of a block `otherwise`
  written inside brackets still end.
- Blocks are indented with one tab for each level.
- One statement, member or match arm stands on each line.
- A line that begins with `requires`, or with `has` and a name, one tab deeper than a declaration, continues it, so a
  clause reads the same on its declaration's line and on a line of its own below it; a declaration may use both. Where
  clauses stand below, a blank line follows the last of them, unless `end` follows.
- Spaces, tabs inside a line and comments separate tokens.

### Comments

```text
line_comment  = '//' { any character but a newline }
block_comment = '/*' { any character } '*/'
doc_comment   = '///' { any character but a newline }
```

Block comments do not nest. A first line that starts with `#!` is ignored.

### Names

```text
Name       = ( letter | '_' ) { letter | digit | '_' }
value_name = Name | 'from' | 'to'
```

`letter` is `A` to `Z` or `a` to `z`. A name that starts with `__` is reserved. `_` alone discards a value.
`value_name` names a value: a local, a constant, a field, or what a pattern, a loop, a condition, a `match` arm or a
handler binds.

### Keywords

These words are reserved:

```text
and          as           async        await        break        consumes     continue     countof
default      destructs    else         end          enum         export       extends      extension
fallthrough  false        for          function     gives        if           ignore       implements
in           int          interface    is           let          match        mod          mutates
noncopyable  not          or           otherwise    panic        parallel     public       requires
return       returns      self         Self         service      shl          shr          sizeof
static       then         throw        throws       true         try          type         typealias
union        upto         uses         var          where        while        with         xor
_
```

A keyword may name a function, a parameter, an enum case or a union case.

These words are names, with a meaning of their own in one place:

| Word | Place |
|------|-------|
| `test` | before a quoted name, at the top level |
| `from` | in `Type from literal` |
| `to` | between the bounds of a range |
| `spawn` | before a factory call |
| `has` | begins a clause of a foreign type, a foreign function, a service, a message or a `parallel` loop |
| `stopPolicy`, `backlogPolicy`, `workers`, `library`, `symbol` | after `has` |
| `foreign` | before `type`, `function` or `pointer`, in a declaration |
| `pointer` | after `foreign`, in a declaration |
| `unrun` | after the end of a message, before a label |
| `borrowed` | between `returns` and a type |
| `lazy` | before a parameter's name |
| `captures` | after `mutates`, at the end of a function type |
| `bits` | before `(`, after `=` in a typealias |
| `min`, `max` | the open end of a range pattern |
| `frozen` | before `with`, in a type |

### Literals

```text
Integer     = digit { digit | '_' }
            | '0x' hex_digit { hex_digit | '_' }
            | '0b' bin_digit { bin_digit | '_' }
            | '0o' oct_digit { oct_digit | '_' }
FloatNumber = digit { digit | '_' } '.' digit { digit | '_' } [ ( 'e' | 'E' ) [ '+' | '-' ] digit { digit } ]
String      = '"' { character | escape | interpolation } '"'
ByteString  = 'b"' { character | escape } '"'
Character   = '\'' ( character | escape ) '\''          (* one grapheme cluster *)

escape        = '\' ( 'n' | 't' | 'r' | '0' | '\' | '"' | '\'' | '{' | '}'
                    | 'x' hex_digit hex_digit
                    | 'u' hex_digit hex_digit hex_digit hex_digit )
interpolation = '{' expr [ ':' format ] '}'
```

A string does not span lines. A byte string has no interpolation and no `\{` or `\}`.

### Labels

```text
Label    = '\'' ( letter | '_' | '-' ) { letter | digit | '_' | '-' } '\''
TestName = '\'' { any character but '\'' and newline | escape } '\''
```

### Operators and Punctuation

```text
+  -  *  /  =  ==  !=  <  <=  >  >=  (  )  [  ]  {  }  ,  :  .
```

## Program Structure

```text
program     = { declaration NEWLINE }
declaration = function_decl | top_level_let | type_decl | foreign_type_decl | foreign_pointer_decl | service_decl
            | enum_decl | union_decl | interface_decl | extension_decl | typealias_decl | test_decl

visibility  = 'export' | 'public'
```

A program is one `.maxon` file or a directory of them. There are no imports and no top-level statements.
Declaration order does not matter. `test_decl` appears in `*.maxtest` files.

```maxon
function main() returns ExitCode
	print("Hello\n")
	return 0
end 'main'
```

### Conditional Compilation

```text
conditional = '#if' condition NEWLINE block_lines
              { '#elseif' condition NEWLINE block_lines }
              [ '#else' NEWLINE block_lines ]
              '#endif' NEWLINE
condition   = 'not' condition | condition 'and' condition | condition 'or' condition
            | '(' condition ')' | Name '(' ( Name | 'true' | 'false' ) ')'
```

A directive starts its line. `block_lines` are whole declarations, members or statements, one tab deeper than
the directives. `not` binds tightest, then `and`, then `or`. The conditions are in
[Conditional Compilation](LANGUAGE_REFERENCE.md#conditional-compilation).

```maxon
function main() returns ExitCode
	#if os(Windows)
		print("windows\n")
	#elseif os(Linux) and arch(x64)
		print("linux\n")
	#else
		print("other\n")
	#endif
	return 0
end 'main'
```

## Declarations

A block that closes a declaration is `'end' [ end_label ]`. The label of a declaration is its quoted name.

```text
end_label = Label | TestName
```

### Functions

```text
function_decl = [ visibility ] [ 'static' ] 'function' any_name
                '(' [ parameters ] ')' [ uses_clause ]
                [ 'returns' [ 'borrowed' ] type ] [ 'throws' type ] [ where_clause ]
                [ backlog_clause ] { requires_clause }
                function_body 'end' [ end_label ] [ unrun_body ]
unrun_body    = 'unrun' Label function_body 'end' [ end_label ]
any_name      = Name | keyword

parameters    = receiver 'self' { ',' parameter } | parameter { ',' parameter }
receiver      = 'mutates' | 'consumes' | 'destructs'
parameter     = [ 'lazy' | convention ] ( any_name | '_' ) [ type ] [ '=' expr ]
convention    = 'mutates' | 'consumes'

function_body = NEWLINE [ INDENT { statement NEWLINE }+ DEDENT ]

backlog_clause  = 'has' 'backlogPolicy' ( type | 'self' '.' Name )
requires_clause = 'requires' expr
```

`backlog_clause` belongs to a message of a [service](#services), and `unrun_body` follows a message of a service whose
stop policy may drop a message: `Discard`, or one the program writes.

A function states its preconditions with `requires` clauses, which end its header:

```maxon
typealias Count = int(0 to 100)

function half(n Count) returns Count requires n >= 2
	return n / 2
end 'half'

function add(mutates total Count, n Count = 1)
	total = try total + n otherwise total
end 'add'

function main() returns ExitCode
	var total = half(8)
	add(total, n: 2)
	print("{total}\n")
	return 0
end 'main'
```

### Types

```text
type_decl  = [ visibility ] 'type' Name [ 'is' 'noncopyable' ] [ uses_clause ] [ conforms_clause ]
             [ where_clause ] NEWLINE
             [ INDENT { type_member NEWLINE }+ DEDENT ]
             'end' [ end_label ]
type_member = typealias_decl | field_decl | static_let | function_decl
field_decl  = [ visibility ] ( 'let' | 'var' ) value_name ( 'as' type | '=' expr )
static_let  = [ visibility ] 'static' 'let' value_name '=' expr
```

```maxon
typealias Count = int(0 to 100)

type Counter
	static let step = 1
	var count as Count
	let limit = 10 as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function bump(mutates self)
		count = try count + Counter.step otherwise count
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bump()
	print("{c.count} of {c.limit}\n")
	return 0
end 'main'
```

### Foreign Types

```text
foreign_type_decl = [ visibility ] 'foreign' 'type' Name [ uses_clause ] 'has' 'library' expr NEWLINE
                    [ INDENT { foreign_member NEWLINE }+ DEDENT ]
                    'end' [ end_label ]
foreign_member    = type_member | foreign_function
foreign_function  = [ visibility ] 'foreign' 'function' any_name '(' [ parameter { ',' parameter } ] ')'
                    [ 'returns' type ] [ 'has' 'symbol' plain_string ]
foreign_pointer_decl = [ visibility ] 'foreign' 'pointer' Name
```

A `foreign function` has no body and no `end`, and a `foreign pointer` is one line. A `plain_string` is a string literal
with no interpolation: the name of the C function that the declaration calls, where that is not the declaration's own. See [Foreign Libraries](LANGUAGE_REFERENCE.md#foreign-libraries).

```maxon
#if os(Windows) and arch(x64)
	foreign type Maths has library "ucrtbase.dll"
		foreign function cos(x CDouble) returns CDouble
		foreign function squareRoot(x CDouble) returns CDouble has symbol "sqrt"
	end 'Maths'
#endif
```

### Services

```text
service_decl = [ visibility ] 'service' Name [ 'is' 'noncopyable' ] [ uses_clause ]
               [ conforms_clause ] [ where_clause ] [ stop_clause ] NEWLINE
               [ INDENT { type_member NEWLINE }+ DEDENT ]
               'end' [ end_label ]
stop_clause  = 'has' 'stopPolicy' ( type | 'self' '.' Name )
```

The `export` and `public` instance methods of a service are its messages. `spawn` starts one
(see [spawn, async, await](#spawn-async-await)). `stop_clause` says what a stop does with the messages still queued: a
service with `has stopPolicy Drain` runs them, and one with `has stopPolicy Discard` runs none of them, but the
`unrun_body` of each that has one. `stop_clause` may also name
[a stop policy of the program's own](LANGUAGE_REFERENCE.md#a-stop-policy-of-your-own), a type or a field of the service
that holds one, which decides for each message. A declaration with no `stop_clause` is refused (E3908).

```maxon
typealias Count = int(0 to 1000)

service Tally has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function add(mutates self, n Count)
		count = try count + n otherwise count
	end 'add'

	export function total() returns Count
		return count
	end 'total'
end 'Tally'

function main() returns ExitCode
	let tally = spawn Tally.create()
	try tally.add(3) otherwise ignore
	let n = try await tally.total() otherwise 0
	print("{n}\n")
	tally.stop()
	return 0
end 'main'
```

### Enums

```text
enum_decl    = [ visibility ] 'enum' Name [ conforms_clause ] NEWLINE
               [ INDENT { enum_member NEWLINE }+ DEDENT ]
               'end' [ end_label ]
enum_member  = enum_case | static_let | function_decl
enum_case    = any_name [ '=' expr ] | case_literal
case_literal = String | Character
```

A `case_literal` is a case whose name is its raw value.

```maxon
enum Color
	red = 1
	green = 2

	function isWarm() returns bool
		return self == Color.red
	end 'isWarm'
end 'Color'

enum Mark
	"+"
	"-"
end 'Mark'

function main() returns ExitCode
	print("{Color.red.isWarm()} {Mark.allCases.count()}\n")
	return 0
end 'main'
```

### Unions

```text
union_decl   = [ visibility ] 'union' Name [ 'is' 'noncopyable' ] [ uses_clause ] [ conforms_clause ]
               [ where_clause ] NEWLINE
               [ INDENT { union_member NEWLINE }+ DEDENT ]
               'end' [ end_label ]
union_member = union_case | static_let | function_decl
union_case   = any_name [ '(' [ payload { ',' payload } ] ')' ] [ '=' expr ] | case_literal
payload      = [ convention ] ( any_name | '_' ) type
```

A payload is not named `let` and has no default value.

```maxon
typealias Size = int(0 to 1000)

union Shape
	square(side Size)
	rect(width Size, height Size)
	empty
end 'Shape'

function main() returns ExitCode
	let s = Shape.rect(4, height: 2)
	match s 'kind'
		square(side) then print("{side}\n")
		rect(w, h) then print("{w} {h}\n")
		empty then print("none\n")
	end 'kind'
	return 0
end 'main'
```

### Interfaces

```text
interface_decl = [ visibility ] 'interface' Name
                 [ uses_clause [ extends_clause ] | extends_clause [ uses_clause ] ]
                 [ where_clause ] [ 'requires' 'service' ] NEWLINE
                 [ INDENT { interface_member }+ DEDENT ]
                 'end' [ end_label ]
interface_member = typealias_decl NEWLINE | signature
signature      = [ 'static' ] 'function' any_name '(' [ parameters ] ')'
                 [ 'returns' [ 'borrowed' ] type ] [ 'throws' type ] { requires_clause } NEWLINE
```

The `requires` clauses of a signature are the preconditions of every method that meets it. `requires service`
holds those methods to the rules of a service's message.

```maxon
typealias Count = int(0 to 100)

interface Shape
	function scaled(by Count) returns Count requires by > 0
end 'Shape'

interface Named extends Shape
	function name() returns String
end 'Named'

type Unit implements Named
	static function create() returns Self
		return Self{}
	end 'create'

	function scaled(by Count) returns Count
		return by
	end 'scaled'

	function name() returns String
		return "unit"
	end 'name'
end 'Unit'

function main() returns ExitCode
	let u = Unit.create()
	print("{u.name()} {u.scaled(2)}\n")
	return 0
end 'main'
```

### Extensions

```text
extension_decl   = [ visibility ] 'extension' extended_name [ conforms_clause ] [ where_clause ] NEWLINE
                   [ INDENT { extension_member NEWLINE }+ DEDENT ]
                   'end' [ end_label ]
extended_name    = 'int' | qualified_name
extension_member = typealias_decl | static_let | function_decl
qualified_name   = { ( Name | 'export' ) '.' } Name
```

```maxon
extension int
	function show()
		print("{self}\n")
	end 'show'
end 'int'

typealias Count = int(0 to 100)

function main() returns ExitCode
	let n = 4 as Count
	n.show()
	return 0
end 'main'
```

### Typealiases

```text
typealias_decl = [ visibility ] 'typealias' Name '=' ( range_alias | function_type | instance_alias )
range_alias    = ( 'int' | Name ) '(' bound [ ( 'to' | 'upto' ) bound ] ')' [ 'implements' type ]
bound          = [ '-' ] ( Integer | FloatNumber | Name '.' Name )
function_type  = 'function' '(' [ function_param { ',' function_param } ] ')' [ 'returns' type ]
                 [ 'mutates' 'captures' ]
function_param = [ convention ] type
instance_alias = qualified_name_or_self [ 'with' [ count ] alias_arguments ]
               | '(' type { ',' type }+ ')'
qualified_name_or_self = { ( Name | 'export' ) '.' } ( Name | 'Self' )
alias_arguments = '(' type { ',' type } ')' | type { ',' type }
```

`int(a to b)` includes `b`, `int(a upto b)` does not. `float(a to b)`, `float32(a to b)` and `bits(n)` are range aliases too.

```maxon
typealias Age = int(0 to 150)

typealias Small = int(0 upto i8.max) implements Age

typealias Ratio = float(0.0 to 1.0)

typealias Sample = float32(0.0 to 1.0)

typealias Word = bits(64)

typealias Step = function(Age) returns Age

typealias Ages = Array with Age

typealias Table = Map with String, Age

typealias Pair = (Age, String)

typealias Row = FixedArray with 3 Age

function main() returns ExitCode
	return 0
end 'main'
```

### Top-Level Bindings

```text
top_level_let = [ visibility ] 'let' value_name '=' expr
```

```maxon
let greeting = "hi"

export let limit = 10 * 4

function main() returns ExitCode
	print("{greeting} {limit}\n")
	return 0
end 'main'
```

### Tests

```text
test_decl = 'test' ( Label | TestName ) function_body 'end' end_label
```

A test's `end` repeats its name.

```maxon
test 'two and two make four'
	Expect.equal(2 + 2, expected: 4)
end 'two and two make four'
```

## Type Clauses

```text
type            = qualified_type [ 'with' [ count ] type_arguments ] | tuple_type
qualified_type  = { ( Name | 'export' ) '.' } ( Name | 'Self' | 'int' )
tuple_type      = '(' type { ',' type }+ ')'
type_arguments  = '(' type { ',' type } ')' | type
count           = [ '-' ] Integer

uses_clause     = 'uses' Name { ',' Name } [ ',' ]
conforms_clause = 'implements' type { ',' type }
extends_clause  = 'extends' type { ',' type }
where_clause    = 'where' constraint { ',' constraint }
constraint      = Name 'implements' type { 'and' type }
```

A `count` is the size of a fixed-size type. A function type is written only in a
[typealias](#typealiases).

```maxon
typealias Count = int(0 to 100)

type Box uses Item where Item implements Stringable
	var item as Item

	static function create(consumes item Item) returns Self
		return Self{item: item}
	end 'create'

	function show() returns String
		return "{item}"
	end 'show'
end 'Box'

typealias CountBox = Box with Count

typealias Row = FixedArray with 3 Count

function main() returns ExitCode
	let b = CountBox.create(3)
	let row = Row from [1, 2, 3]
	print("{b.show()} {row.count()}\n")
	return 0
end 'main'
```

## Statements

```text
block     = NEWLINE INDENT { statement NEWLINE }+ DEDENT
statement = let_stmt | destructure_stmt | discard_stmt | if_stmt | line_if_stmt | if_try_stmt
          | while_stmt | for_stmt | match | try_block | throw_stmt | return_stmt | break_stmt
          | continue_stmt | tuple_assign_stmt | assign_stmt | expr
```

### Variables and Assignment

```text
let_stmt          = 'let' value_name '=' expr
                  | 'var' value_name ( '=' expr | 'as' type )
destructure_stmt  = ( 'let' | 'var' ) '(' bind_name { ',' bind_name }+ ')' '=' expr
bind_name         = value_name | '_'
assign_stmt       = expr '=' expr
tuple_assign_stmt = '(' target { ',' target }+ ')' '=' expr
target            = [ 'let' | 'var' ] bind_name
discard_stmt      = '_' '=' expr
```

```maxon
typealias Num = int(0 to 10)

function pair() returns (Num, Num)
	return (1, 2)
end 'pair'

function main() returns ExitCode
	var (a, b) = pair()
	(a, b) = (b, a)
	(a, let c) = (b, a)
	_ = pair()
	print("{a} {b} {c}\n")
	return 0
end 'main'
```

### if

```text
if_stmt      = 'if' expr Label block 'end' [ end_label ] [ 'else' else_part ]
else_part    = if_stmt | if_try_stmt | Label block 'end' [ end_label ]
line_if_stmt = 'if' expr 'then' line_statement
line_statement = throw_stmt | return_stmt | break_stmt | continue_stmt | discard_stmt | assign_stmt | expr

if_try_stmt  = 'if' [ ( 'let' | 'var' ) bind_name '=' ] 'try' expr Label block 'end' [ end_label ]
               [ 'else' ( if_stmt | if_try_stmt | [ '(' value_name ')' ] Label block 'end' [ end_label ] ) ]
```

A single-line `if` has no label, `end` or `else`.

```maxon
enum Bad implements Error
	negative
end 'Bad'

typealias Num = int(-100 to 100)

function check(n Num) returns Num throws Bad
	if n < 0 then throw Bad.negative
	return n
end 'check'

function main() returns ExitCode
	if let v = try check(1) 'ok'
		print("{v}\n")
	end 'ok' else (e) 'failed'
		match e 'kind'
			negative then print("negative\n")
		end 'kind'
	end 'failed'
	return 0
end 'main'
```

### Loops

```text
while_stmt = 'while' expr [ requires_clause ] Label block 'end' [ end_label ]

for_stmt   = 'for' [ 'mutates' ] loop_vars 'in' loop_range Label block 'end' [ end_label ]
           | 'parallel' loop_vars 'in' loop_range [ workers_clause ] Label block 'end' [ end_label ]
loop_vars  = bind_name | '(' bind_name { ',' bind_name }+ ')'
loop_range = expr [ ( 'to' | 'upto' ) expr ]
workers_clause = 'has' 'workers' expr

break_stmt    = 'break' [ Label ]
continue_stmt = 'continue' [ Label ]
```

The expression after `requires` is the invariant of a `while`. `for mutates` lends each element of an array to
change. `parallel` runs its iterations at once; `has workers n` is the most chunks of the loop that run together.

```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

function main() returns ExitCode
	var i = 0 as Num
	while i < 10 requires i <= 10 'count'
		i = i + 1
	end 'count'
	var xs = Nums.filled(4, value: 1)
	for mutates x in xs 'grow'
		x = try x + 1 otherwise x
	end 'grow'
	parallel (n, x) in xs.enumerated() has workers 2 'square'
		x = try (n as Num) * (n as Num) otherwise 0
	end 'square'
	for n in 0 upto 4 'outer'
		if n == 1 then continue
		if n == 3 then break 'outer'
		print("{n}\n")
	end 'outer'
	return 0
end 'main'
```

### match

```text
match       = 'match' [ 'consumes' ] expr Label NEWLINE
              [ INDENT { match_arm NEWLINE }+ DEDENT ]
              'end' [ end_label ]
match_arm   = arm_patterns arm_action
arm_patterns = 'default' | pattern { 'or' NEWLINE pattern }
arm_action  = 'then' statement [ 'and' 'fallthrough' ]
            | 'gives' expr
            | panic_expr
            | 'throws' expr

pattern     = 'min' ( 'to' | 'upto' ) literal_pattern
            | case_pattern
            | literal_pattern [ ( 'to' | 'upto' ) ( 'max' | literal_pattern ) ]
case_pattern = any_name [ '.' any_name ] [ '(' [ binding { ',' binding } ] ')' ]
binding     = [ 'mutates' ] value_name | '_'
literal_pattern = integer_literal | float_literal | String | Character | 'true' | 'false'
```

A `match` is a statement or an expression. As a statement its arms use `then`; as an expression, `gives`. After
`or`, the next pattern starts a new line.

```maxon
typealias Score = int(0 to 100)

function grade(s Score) returns String
	return match s 'band'
		min upto 50 gives "low"
		50 or
		51 gives "middle"
		90 to max gives "high"
		default gives "other"
	end 'band'
end 'grade'

function main() returns ExitCode
	let s = 95 as Score
	match s 'report'
		0 then print("zero ") and fallthrough
		1 to 100 then print("{grade(s)}\n")
		default panic("no grade")
	end 'report'
	return 0
end 'main'
```

### try Blocks, throw, return

```text
try_block   = 'try' Label block 'end' [ end_label ] [ 'otherwise' [ '(' value_name ')' ] handler ]
handler     = Label block 'end' [ end_label ] | panic_expr | 'throws' expr
throw_stmt  = 'throw' expr
return_stmt = 'return' [ expr ]
```

```maxon
enum Bad implements Error
	no
end 'Bad'

function risky(ok bool) throws Bad
	if not ok then throw Bad.no
	return
end 'risky'

function main() returns ExitCode
	try 'work'
		risky(true)
		risky(false)
	end 'work' otherwise (e) 'failed'
		match e 'kind'
			no then print("no\n")
		end 'kind'
	end 'failed'
	return 0
end 'main'
```

### Destructors

A destructor is a method whose receiver is `destructs self` (see [Functions](#functions)). A value of its type
ends by a call of one.

```maxon
typealias Code = int(0 to 999)

type Txn
	var code as Code

	static function begin(code Code) returns Txn
		return Txn{code: code}
	end 'begin'

	function commit(destructs self)
		print("commit {code}\n")
	end 'commit'
end 'Txn'

function main() returns ExitCode
	let t = Txn.begin(7)
	t.commit()
	return 0
end 'main'
```

## Expressions

### Precedence

Highest first. Binary operators associate to the left; the conditional associates to the right.

| Level | Operators |
|-------|-----------|
| 1 | `.` member, `()` call, `from` |
| 2 | `-` negation, `not` |
| 3 | `async`, `await` |
| 4 | `as` |
| 5 | `*` `/` `mod` |
| 6 | `+` `-` |
| 7 | `shl` `shr` |
| 8 | `==` `!=` `<` `<=` `>` `>=` |
| 9 | `and` |
| 10 | `xor` |
| 11 | `or` |
| 12 | `to` `upto` |
| 13 | `a if condition else b` |
| 14 | `try`, `otherwise` |

```text
expr = primary
     | expr '.' ( Name | Integer | keyword )
     | expr '(' [ argument { ',' argument } ] ')'
     | expr 'from' expr
     | ( '-' | 'not' ) expr
     | ( 'async' | 'await' ) expr
     | expr 'as' type
     | expr binary_operator expr
     | expr ( 'to' | 'upto' ) expr
     | expr 'if' expr 'else' expr
     | 'try' expr [ 'otherwise' fallback ]

binary_operator = '*' | '/' | 'mod' | '+' | '-' | 'shl' | 'shr'
                | '==' | '!=' | '<' | '<=' | '>' | '>=' | 'and' | 'xor' | 'or'
argument        = [ any_name ':' ] expr
```

The `(` of a call follows its callee with no space. The operand of a unary `-` is not itself a `-` or `not`
expression.

### Primary Expressions

```text
primary = integer_literal | float_literal | String | ByteString | Character | 'true' | 'false'
        | struct_literal | collection_literal | 'self' | name_expr | spawn_expr | panic_expr
        | match | closure | type_query | tuple | '(' expr ')'

integer_literal    = [ '-' ] Integer
float_literal      = [ '-' ] FloatNumber
name_expr          = Name | 'Self' | 'int' | 'export' | keyword
struct_literal     = ( Name | 'Self' ) '{' [ field { ',' field } ] '}'
field              = value_name ':' expr
collection_literal = '[' [ expr { ',' expr } | expr ':' expr { ',' expr ':' expr } ] ']'
tuple              = '(' expr { ',' expr }+ ')'
panic_expr         = 'panic' '(' String ')'
type_query         = ( 'sizeof' | 'countof' ) '(' type ')'
```

`Self`, `int` and `export` stand before a `.`. A `keyword` is a `name_expr` where it names a parameter and
cannot start something else. A `-` written against a number is part of the literal.

```maxon
typealias Num = int(-100 to 100)

type Point
	export var x as Num
	export var y as Num

	static function create(x Num, y Num) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(1, y: -2)
	let list = [1, 2, 3]
	let ages = ["ada": 36]
	let t = (p.x, "a")
	let bytes = b"hi"
	let c = 'é'
	print("{t.0} {list.count()} {ages.count()} {bytes.count()} {c} {sizeof(Num)}\n")
	return 0
end 'main'
```

### Casts

```text
cast = expr 'as' type
```

```maxon
typealias Small = int(0 to 10)

typealias Real = float(0.0 to 100.0)

function main() returns ExitCode
	let n = 3 as Small
	let f = n as Real
	print("{f}\n")
	return 0
end 'main'
```

### Closures

```text
closure       = 'function' '(' [ closure_param { ',' closure_param } ] ')' [ 'returns' type ] 'gives' expr
closure_param = [ convention ] ( any_name | '_' ) [ type ]
```

```maxon
typealias Num = int(0 to 1000)

typealias Step = function(Num) returns Num

function apply(f Step, n Num) returns Num
	return f(n)
end 'apply'

function main() returns ExitCode
	let add = 2 as Num
	print("{apply(function(n) gives try n + add otherwise 0, n: 1)}\n")
	return 0
end 'main'
```

### try and otherwise

```text
try_expr = 'try' expr [ 'otherwise' fallback ]
fallback = 'ignore'
         | return_stmt | break_stmt | continue_stmt | throw_stmt
         | expr                                  (* a value, or panic_expr *)
         | [ '(' value_name ')' ] Label block 'end' [ end_label ]
```

```maxon
typealias Num = int(0 to 100)

enum Bad implements Error
	odd
end 'Bad'

function half(n Num) returns Num throws Bad
	if n mod 2 != 0 then throw Bad.odd
	return n / 2
end 'half'

function main() returns ExitCode
	let a = try half(3) otherwise 0
	try half(5) otherwise ignore
	let b = try half(7) otherwise return 1
	let c = try half(9) otherwise (e) 'failed'
		match e 'kind'
			odd then print("odd\n")
		end 'kind'
		return 1
	end 'failed'
	print("{a} {b} {c}\n")
	return 0
end 'main'
```

### spawn, async, await

```text
spawn_expr = 'spawn' expr            (* a call of a service's static factory *)
async_expr = 'async' expr            (* a call *)
await_expr = 'await' expr            (* a promise *)
```

`spawn` gives the service's owner. `async` starts a call of a function, a method, a closure or a built-in, but not of
a case of a union, as a coroutine and gives its promise. `await` waits for a promise.

```maxon
typealias Num = int(0 to 100)

function square(n Num) returns Num
	return try n * n otherwise 0
end 'square'

function main() returns ExitCode
	let pending = async square(4)
	print("{await pending}\n")
	return 0
end 'main'
```

## Block Labels

Every block takes a label where it opens. `end` may repeat it, and a test's `end` must.

| Block | Label |
|-------|-------|
| function, method | after `end`: its name |
| type, service, enum, union, interface, extension | after `end`: its name |
| test | its name, on both lines |
| `if`, `else`, `while`, `for`, `parallel`, `match`, `try`, `otherwise` | chosen by the writer |

A label after `end` is the block's own. A block does not reuse the label of a block around it, or the name of
the function or type it is in. `break` and `continue` take the label of a loop.

## Tokens

The lexer takes the longest match at each position, and a keyword before a `Name`.

| Token | Text |
|-------|------|
| `Name` | see [Names](#names) |
| `Integer`, `FloatNumber`, `String`, `ByteString` | see [Literals](#literals) |
| `Label`, `TestName` | see [Labels](#labels); in an expression either is a `Character` |
| `keyword` | see [Keywords](#keywords) |
| `#if` `#elseif` `#else` `#endif` | see [Conditional Compilation](#conditional-compilation) |
| operators and punctuation | see [Operators and Punctuation](#operators-and-punctuation) |
| `NEWLINE`, `INDENT`, `DEDENT` | see [Layout](#layout) |
