---
feature: syntax-error-lost-names
status: stable
keywords: [syntax error, lexer, recovery, consequence, E2073]
category: diagnostics
---

# Names a syntax error left unread

## Documentation

A line that the lexer refuses takes nothing but itself: the parse goes on at the next line, and every declaration around
it is read. An error that takes the rest of a file, as a block comment that is never closed and a broken `#if` do, and a
declaration abandoned before its name was read, leave the module's names unread in part. A use of a name that the module
then does not declare follows from the syntax error, and only that error is reported: written qualified from another
module or bare in the module itself, in a body or in a declaration. A declaration or a member that a syntax error refused
after its name was read is kept by that name, and so are the typealiases and static lets that the members of an abandoned
declaration write, so that a use finds it, or is taken from the library's declaration of the name, as it is where the source
is whole. Where the module's names were all read, a name it
does not declare is reported as ever.

## Tests

<!-- test: error.a-use-of-a-lost-value-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
$export function gone() returns ExitCode
	return 0
end 'gone'

export function after() returns ExitCode
	return 0
end 'after'

// --- file: x/sub/sub.maxon
export function deeper() returns ExitCode
	return 0
end 'deeper'

// --- file: main.maxon
function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	let a = x.gone()
	x.gone(1)
	let b = x.gone
	x.Gone.make(2)
	let c = x.gone.field.other
	x.counter = 3
	let d = x.sub.gone()
	if try x.gone() 'held'
		return 1
	end 'held'
	_ = x.after()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-use-of-a-lost-value-prints-only-the-syntax-error.maxon:19:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1010: x/specs/syntax-error-lost-names/error.a-use-of-a-lost-value-prints-only-the-syntax-error.maxon:3:1: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.a-use-of-a-lost-type-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
$export type Gone
	export var a as ExitCode

end 'Gone'

export function after() returns ExitCode
	return 0
end 'after'

// --- file: main.maxon
typealias Held = Array with x.Gone

type Holder
	export var one as x.Gone
	export var two = x.gone()

end 'Holder'

union Either
	full(v x.Gone)
	empty
end 'Either'

function takes(g x.Gone, h x.Gone.Element) returns x.Gone throws x.Gone
	g.go()
	return g
end 'takes'

function reads(one Holder, either Either, all Held) returns ExitCode
	one.one.go()
	let w = one.two + 1
	match either 'm'
		full(v) then v.go()
		empty then return 1
	end 'm'
	for item in all 'each'
		item.go()
	end 'each'
	_ = w
	return 0
end 'reads'

function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	return x.after()
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-use-of-a-lost-type-prints-only-the-syntax-error.maxon:47:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1010: x/specs/syntax-error-lost-names/error.a-use-of-a-lost-type-prints-only-the-syntax-error.maxon:3:1: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.a-use-of-a-lost-interface-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
$export interface Gone
	function go()
end 'Gone'

export interface Takes uses E
	function take() returns E
end 'Takes'

// --- file: top/top.maxon
export typealias Lost = x.Takes with x.Gone

// --- file: main.maxon
type Doer implements x.Gone
	export var a as ExitCode

end 'Doer'

type Taker implements top.Lost
	export var a as ExitCode

end 'Taker'

type Box uses E where E implements x.Gone
	export var held as E

end 'Box'

function main() returns ExitCode
	var s as String
	s = 1
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-use-of-a-lost-interface-prints-only-the-syntax-error.maxon:32:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1010: x/specs/syntax-error-lost-names/error.a-use-of-a-lost-interface-prints-only-the-syntax-error.maxon:3:1: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.a-bare-use-of-a-name-its-own-module-lost-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
$export function gone() returns ExitCode
	return 0
end 'gone'

export type Doer implements Gone
	export var a as Gone
	export var b = gone()

end 'Doer'

export function uses(g Gone, h Gone.Element) returns Gone throws Gone
	let a = gone()
	let b = gone
	var c as Gone
	let d = Gone.red
	let e = Gone{a: 1}
	_ = a + b
	return g
end 'uses'

// --- file: main.maxon
function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-bare-use-of-a-name-its-own-module-lost-prints-only-the-syntax-error.maxon:26:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1010: x/specs/syntax-error-lost-names/error.a-bare-use-of-a-name-its-own-module-lost-prints-only-the-syntax-error.maxon:3:1: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.a-member-a-type-lost-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
export type T
	export var a as ExitCode

	export static $function gone() returns ExitCode
		return 0
	end 'gone'

	$export typealias Gone = int(0 to 1)
end 'T'

export enum E
	red
	$gone
end 'E'

// --- file: main.maxon
function takes(a x.T.Gone)
	_ = a
end 'takes'

function main() returns ExitCode
	let a = x.T.gone()
	let b = x.T.there
	let c = x.E.gone
	var s as String
	s = 1
	return 0
end 'main'
```
```maxoncstderr
error E1010: x/specs/syntax-error-lost-names/error.a-member-a-type-lost-prints-only-the-syntax-error.maxon:6:16: unexpected character '$'; remove it, or move it into a string literal or a comment
error E1010: x/specs/syntax-error-lost-names/error.a-member-a-type-lost-prints-only-the-syntax-error.maxon:10:2: unexpected character '$'; remove it, or move it into a string literal or a comment
error E1010: x/specs/syntax-error-lost-names/error.a-member-a-type-lost-prints-only-the-syntax-error.maxon:15:2: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.a-member-an-extension-lost-prints-only-the-syntax-error -->
```maxon
// --- file: x/x.maxon
export type T
	export var a as ExitCode

	export static function make() returns Self
		return Self{a: 0}
	end 'make'
end 'T'

extension T
	export static $function gone() returns ExitCode
		return 0
	end 'gone'
end 'T'

// --- file: main.maxon
function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	let a = x.T.gone()
	let made = x.T.make()
	let b = made.other()
	_ = made.a
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-member-an-extension-lost-prints-only-the-syntax-error.maxon:20:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1010: x/specs/syntax-error-lost-names/error.a-member-an-extension-lost-prints-only-the-syntax-error.maxon:12:16: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: error.an-unterminated-block-comment-loses-the-names-after-it -->
```maxon
// --- file: x/x.maxon
export function after() returns ExitCode
	return 0
end 'after'

/* never closed
export function gone() returns ExitCode
	return 0
end 'gone'

// --- file: main.maxon
function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	let a = x.gone()
	_ = x.after()
	return a
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.an-unterminated-block-comment-loses-the-names-after-it.maxon:15:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E1007: x/specs/syntax-error-lost-names/error.an-unterminated-block-comment-loses-the-names-after-it.maxon:7:1: Unterminated block comment
```

<!-- test: error.a-broken-directive-loses-the-names-after-it -->
```maxon
// --- file: x/x.maxon
export function after() returns ExitCode
	return 0
end 'after'

#if os windows
	export function w() returns ExitCode
		return 0
	end 'w'
#endif

export function gone() returns ExitCode
	return 0
end 'gone'

// --- file: main.maxon
function other()
	var s as String
	s = 1
end 'other'

function main() returns ExitCode
	let a = x.gone()
	_ = x.after()
	return a
end 'main'
```
```maxoncstderr
error E3005: specs/syntax-error-lost-names/error.a-broken-directive-loses-the-names-after-it.maxon:20:2: cannot assign a value of type 'int' to variable 's', which holds 'String'
error E2065: x/specs/syntax-error-lost-names/error.a-broken-directive-loses-the-names-after-it.maxon:7:8: Malformed '#if' condition. Expected a predicate call -- 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap' -- optionally combined with 'and', 'or', 'not' and parentheses
```

<!-- test: error.a-name-a-module-that-lost-none-does-not-declare-is-reported -->
```maxon
// --- file: x/x.maxon
export function before() returns ExitCode
	let s = "never closed
	return 0
end 'before'

export function other() returns String
	return 1
end 'other'

// --- file: main.maxon
function main() returns ExitCode
	return x.typo()
end 'main'
```
```maxoncstderr
error E2073: specs/syntax-error-lost-names/error.a-name-a-module-that-lost-none-does-not-declare-is-reported.maxon:14:11: module x declares no 'typo'
error E1002: x/specs/syntax-error-lost-names/error.a-name-a-module-that-lost-none-does-not-declare-is-reported.maxon:4:10: Unterminated string literal
error E3005: x/specs/syntax-error-lost-names/error.a-name-a-module-that-lost-none-does-not-declare-is-reported.maxon:9:2: Cannot return 'int' from function declared to return 'String'
```

<!-- test: error.a-member-typealias-a-syntax-error-refused-is-no-second-error -->
```maxon
// --- file: x/x.maxon
export type T
	export var a as ExitCode

	export typealias Gone = int(0 to )
end 'T'

// --- file: main.maxon
function takes(a x.T.Gone)
	_ = a
end 'takes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: x/specs/syntax-error-lost-names/error.a-member-typealias-a-syntax-error-refused-is-no-second-error.maxon:6:35: Expected a float, an integer or a name but got ')'
```

<!-- test: error.recovery-throws-a-refused-union -->
```maxon
union Bad
	broken(value )
end 'Bad'

function work() throws Bad
end 'work'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/syntax-error-lost-names/error.recovery-throws-a-refused-union.maxon:3:15: Expected 'Self', 'export', 'int', '(' or a name but got ')'
```

<!-- test: error.recovery-bind-a-refused-interface -->
```maxon
interface Peeks uses (
	function peek() returns ExitCode
end 'Peeks'

typealias Look = Peeks with ExitCode

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/syntax-error-lost-names/error.recovery-bind-a-refused-interface.maxon:2:22: Expected a name but got '('
```

<!-- test: error.recovery-raw-values-use-a-refused-create -->
```maxon
type Meta
	let on as bool

	static function create(on bool) returns Self
		let x =
		return Self{on: on}
	end 'create'
end 'Meta'

enum Flags
	first = Meta.create(true)
	second = Meta.create(false)
end 'Flags'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/syntax-error-lost-names/error.recovery-raw-values-use-a-refused-create.maxon:6:10: Expected expression but got '\n'
```

<!-- test: error.recovery-whole-declarations-still-refuse-wrong-uses -->
```maxon
type Bad
	var code as ExitCode
end 'Bad'

function work() throws Bad
end 'work'

interface Peeks
	function peek() returns ExitCode
end 'Peeks'

typealias Look = Peeks with ExitCode

type Meta
	let on as bool

	static function create(on bool) returns Self
		print("made\n")
		return Self{on: on}
	end 'create'
end 'Meta'

enum Flags
	first = Meta.create(true)
end 'Flags'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3113: specs/syntax-error-lost-names/error.recovery-whole-declarations-still-refuse-wrong-uses.maxon:6:10: 'throws Bad' names no declared enum or union. A caught error is decoded off the DECLARED clause, so the clause has to name the type whose cases it decodes into
error E2055: specs/syntax-error-lost-names/error.recovery-whole-declarations-still-refuse-wrong-uses.maxon:13:18: Type 'Peeks' has no associated types
error E3220: specs/syntax-error-lost-names/error.recovery-whole-declarations-still-refuse-wrong-uses.maxon:25:10: the initializer of 'Flags.first' calls 'Meta.create': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: error.recovery-throws-a-union-with-a-refused-header -->
```maxon
union Bad uses (
	broken(value )
end 'Bad'

function work() throws Bad
end 'work'

function workAgain() throws Bad
end 'workAgain'

function use()
	_ = Bad.broken(3)
end 'use'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/syntax-error-lost-names/error.recovery-throws-a-union-with-a-refused-header.maxon:2:16: Expected a name but got '('
```

<!-- test: error.a-hidden-member-typealias-a-syntax-error-refused-is-still-found -->
The refused typealias is kept by its name, so it takes the name from the library's `ElementArray` as the written one does:
`main` and `user` are told that, and nothing of the library's type.
```maxon
// --- file: ext/ext.maxon
extension Array
	typealias ElementArray = List with
end 'Array'

// --- file: user/user.maxon
extension Array
	export function count3() returns Count
		var xs = ElementArray.create(3)
		return xs.count()
	end 'count3'
end 'Array'

export function go() returns Count
	return [1, 2].count3()
end 'go'

// --- file: main.maxon
extension Array
	export function spare() returns ElementArray
		return ElementArray.create()
	end 'spare'
end 'Array'

function main() returns ExitCode
	print("{user.go()}")
	return 0
end 'main'
```
```maxoncstderr
error E2010: ext/specs/syntax-error-lost-names/error.a-hidden-member-typealias-a-syntax-error-refused-is-still-found.maxon:4:36: Expected 'Self', 'export', 'int', '(' or a name but got '\n'
error E3008: specs/syntax-error-lost-names/error.a-hidden-member-typealias-a-syntax-error-refused-is-still-found.maxon:21:34: 'ElementArray' is not exported from module ext: mark it 'export' to use it from the project root
error E2004: user/specs/syntax-error-lost-names/error.a-hidden-member-typealias-a-syntax-error-refused-is-still-found.maxon:10:12: Undefined variable 'ElementArray'
```

<!-- test: error.the-members-of-an-extension-a-syntax-error-abandoned-are-kept -->
The head of the extension is refused, so nothing of it is read but the names its members declare.
```maxon
// --- file: ext/ext.maxon
extension Array where
	typealias ElementArray = List with Element
end 'Array'

// --- file: main.maxon
extension Array
	export function spare() returns ElementArray
		return ElementArray.create()
	end 'spare'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: ext/specs/syntax-error-lost-names/error.the-members-of-an-extension-a-syntax-error-abandoned-are-kept.maxon:3:22: Expected a name but got '\n'
error E3008: specs/syntax-error-lost-names/error.the-members-of-an-extension-a-syntax-error-abandoned-are-kept.maxon:9:34: 'ElementArray' is not exported from module ext: mark it 'export' to use it from the project root
```

<!-- test: error.the-members-of-a-type-a-syntax-error-abandoned-are-kept -->
```maxon
// --- file: its/its.maxon
export type Box implements
	export typealias Item = int(0 to 10)
	export static let limit = 3
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'Box'

export interface Holds
	export typealias Held = int(0 to )

	function held() returns Held
end 'Holds'

// --- file: main.maxon
extension its.Box
	export function spare() returns Count
		var i = 0 as Item
		i = limit
		return i
	end 'spare'
end 'Box'

function main() returns ExitCode
	print("{its.Box.make().spare()}")
	return 0
end 'main'
```
```maxoncstderr
error E2010: its/specs/syntax-error-lost-names/error.the-members-of-a-type-a-syntax-error-abandoned-are-kept.maxon:3:27: Expected 'Self', 'export', 'int', '(' or a name but got '\n'
error E2010: its/specs/syntax-error-lost-names/error.the-members-of-a-type-a-syntax-error-abandoned-are-kept.maxon:14:35: Expected a float, an integer or a name but got ')'
```

<!-- test: error.a-case-with-a-payload-that-a-syntax-error-refused-is-no-method -->
```maxon
// --- file: its/its.maxon
export union Shape
	dot
	line(length Count
end 'Shape'

// --- file: main.maxon
function main() returns ExitCode
	let s = its.Shape.line(3)
	match s 'shape'
		dot then return 0
		line(n) then return 1 if n > 2 else 0
	end 'shape'
end 'main'
```
```maxoncstderr
error E2010: its/specs/syntax-error-lost-names/error.a-case-with-a-payload-that-a-syntax-error-refused-is-no-method.maxon:5:19: Expected ')' but got '\n'
```
