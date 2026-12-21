---
feature: expected-expression-error
status: stable
keywords: [parse-error, expression, error-op]
category: diagnostics
---

# Expected-Expression Error

## Documentation

Where the grammar needs an expression and finds a token that cannot start one (a missing right-hand side, a
stray operator, a closing bracket), the parser reports `E2004: Expected expression but got '<token>'` at that
token. Where an expression is optional, as after `return`, such a token ends the statement instead, and the
line's remainder is refused as `E2010: Expected the end of the line but got '<token>'`.

### Error Example

```maxon
function main() returns ExitCode
	let x =
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/expected-expression-error/docs-example-1.maxon:3:9: Expected expression but got '\n'
```

## Tests

<!-- test: return-operator-without-operand -->
```maxon
function main() returns ExitCode
	return * 1
end 'main'
```
```maxoncstderr
error E2010: <fragment>:3:9: Expected the end of the line but got '*'
```

<!-- test: let-rhs-missing -->
```maxon
function main() returns ExitCode
	let x =
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/expected-expression-error/let-rhs-missing.maxon:3:9: Expected expression but got '\n'
```
