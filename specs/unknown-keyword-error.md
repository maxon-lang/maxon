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
error E2001: specs/unknown-keyword-error/docs-example-1.maxon:4:2: unexpected token: 'foo'
```


### Common Solutions

When you see this error, consider:
- Function call: `foo()` instead of `foo`
- Assignment: `foo = 5` instead of `foo`
- Check spelling of keywords: `while`, `if`, `var`, `let`, `return`, `break`

## Tests

<!-- test: bare-identifier -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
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
error E2001: specs/unknown-keyword-error/bare-identifier.maxon:4:2: unexpected token: 'foo'
```

<!-- test: typo-keyword -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	let x = 5
	retur x
end 'main'
```
```maxoncstderr
error E2001: specs/unknown-keyword-error/typo-keyword.maxon:4:2: unexpected token: 'retur'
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
