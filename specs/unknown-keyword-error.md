---
feature: unknown-keyword-error
status: stable
keywords: [parse-error, syntax, keyword]
category: diagnostics
---

# Unknown Keyword Error

## Documentation

Using an undefined keyword or bare identifier as a statement causes a parse error.

### Error Example

```maxon
function main() returns ExitCode
	var x = 0
	foo
		x = 5
	end 'foo'
	return x
end 'main'
```
```maxoncstderr
error E2010: specs/unknown-keyword-error/docs-example-1.maxon:4:3: Expected the end of the indented lines but got 'an indented line'
```

A word that begins no statement is refused where the grammar stops: at the indented line that follows a bare name, or at the token after a word that
is not a keyword (`retur x` is refused at `x`).


### Common Solutions

When you see this error, consider:
- Function call: `foo()` instead of `foo`
- Assignment: `foo = 5` instead of `foo`
- Check spelling of keywords: `while`, `if`, `var`, `let`, `return`, `break`

## Tests

<!-- test: bare-identifier -->
```maxon
function main() returns ExitCode
	var x = 0 as FullRangeInt
	foo
		x = 5
	end 'foo'
	return x
end 'main'
```
```maxoncstderr
error E2010: <fragment>:5:3: Expected the end of the indented lines but got 'an indented line'
```

<!-- test: typo-keyword -->
```maxon
function main() returns ExitCode
	let x = 5
	retur x
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:8: Expected '=', 'and' or the end of the line but got 'x'
```

<!-- test: missing-call-parens -->
```maxon

typealias Integer = int(i64.min to i64.max)

function test() returns Integer
	return 42
end 'test'

function main() returns ExitCode
	test
	return 0
end 'main'
```
```maxoncstderr
error E2001: specs/unknown-keyword-error/missing-call-parens.maxon:10:2: only a call can stand alone as a statement; bind the value with 'let', or discard it with '_ ='
```
