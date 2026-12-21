---
feature: init-from-literal
status: stable
keywords: [InitableFromStringLiteral, literals, interface, cast]
category: type-system
---

# InitableFromStringLiteral

## Documentation

### InitableFromStringLiteral

Types conforming to `InitableFromStringLiteral` can be initialized from string literals using cast syntax. The `init` method receives a `String`:

```maxon
typealias Score = int(i64.min to i64.max)

type MyString implements InitableFromStringLiteral
	var value as String

	static function init(value String) returns MyString
		return MyString{value: value}
	end 'init'

	export function len() returns Score
		return value.byteLength()
	end 'len'
end 'MyString'

function main() returns ExitCode
	let ms = MyString from "hello"
	print("{ms.len()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

### A character literal

There is no interface for a character literal: `<Type> from 'A'` is refused (`E3005`), and a type that is to be
written from text takes a `String` and declares `InitableFromStringLiteral`, as above. The `init` that takes a
`Character` is an ordinary static, called as `CharWrapper.init(character)`.

## Tests

<!-- test: init-from-string-literal-basic -->
```maxon

typealias Integer = int(i64.min to i64.max)

// User-defined type that wraps a String and can be created from string literals
type Wrapper implements InitableFromStringLiteral
	var value as String

	static function init(value String) returns Wrapper
		return Wrapper{value: value.clone()}
	end 'init'

	function len() returns Integer
		return value.byteLength()
	end 'len'
end 'Wrapper'

function main() returns ExitCode
	let w = Wrapper from "hello"
	print("{w.len()}\n")
	return 0
end 'main'
```
```stdout
5
```

<!-- test: init-from-string-literal-empty -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Wrapper implements InitableFromStringLiteral
	var value as String

	static function init(value String) returns Wrapper
		return Wrapper{value: value.clone()}
	end 'init'

	function len() returns Integer
		return value.byteLength()
	end 'len'
end 'Wrapper'

function main() returns ExitCode
	let w = Wrapper from ""
	print("len: {w.len()}\n")
	return 0
end 'main'
```
```stdout
len: 0
```

### A character literal is refused

<!-- test: error.a-type-from-a-character-literal-is-refused -->
`<Type> from 'X'` is refused: a type is written from a string literal or an array literal only, and the library has
no interface for a character literal. The `init` that takes a `Character` is called as any static is, and the author
writes `CharWrapper from "X"` over an `init` that takes a `String`.
```maxon
typealias Integer = int(i64.min to i64.max)

type CharWrapper
	var value as Character

	static function init(value Character) returns CharWrapper
		return CharWrapper{value: value.clone()}
	end 'init'

	function len() returns Integer
		return value.byteLength()
	end 'len'
end 'CharWrapper'

function main() returns ExitCode
	let cw = CharWrapper from 'X'
	print("{cw.len()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:29: 'CharWrapper from' takes a string literal: 'CharWrapper from "text"'
```

<!-- test: error.a-type-from-a-multibyte-character-literal-is-refused -->
The refusal is the form's, whatever the literal holds: a character outside ASCII is no more a string literal than
`'X'` is.
```maxon
typealias Integer = int(i64.min to i64.max)

type CharWrapper
	var value as Character

	static function init(value Character) returns CharWrapper
		return CharWrapper{value: value.clone()}
	end 'init'

	function len() returns Integer
		return value.byteLength()
	end 'len'
end 'CharWrapper'

function main() returns ExitCode
	let cw = CharWrapper from '€'
	print("{cw.len()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:29: 'CharWrapper from' takes a string literal: 'CharWrapper from "text"'
```

<!-- test: error.a-type-from-a-character-literal-at-module-scope-is-refused -->
⭐⭐ **THE SAME REFUSAL AS A TOP-LEVEL INITIALIZER.** A module-scope initializer is read by the body's expression
parser, so the form is the body's and it is refused where it is written.
```maxon
typealias Integer = int(i64.min to i64.max)

type CharWrapper
	var value as Character

	static function init(value Character) returns CharWrapper
		return CharWrapper{value: value.clone()}
	end 'init'

	function len() returns Integer
		return value.byteLength()
	end 'len'
end 'CharWrapper'

let euro = CharWrapper from '€'

function main() returns ExitCode
	print("{euro.len()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:30: 'CharWrapper from' takes a string literal: 'CharWrapper from "text"'
```

