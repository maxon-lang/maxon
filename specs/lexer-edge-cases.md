---
feature: lexer-edge-cases
status: stable
keywords: [lexer, cursor, eof, edge-case]
category: diagnostics
---

# Lexer Edge Cases

## Documentation

Lexer behaviour at source boundaries. A source with no tokens has no `main` (`E3001`). A string that its line or the source ends is unterminated (`E1002`), and an empty character literal is `E2016`. A name, a number or an operator where a declaration is expected, after the last declaration of a source, is the grammar's syntax error `E2010`, `Expected a declaration but got '<token>'`, at the token. Block comments, line endings, stray characters and the byte order mark have cases below.

## Tests

### Empty and minimal source

<!-- test: single-char-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

x
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got 'x'
```

<!-- test: whitespace-only -->
```maxon
   
```
```maxoncstderr
error E3001: No 'main' function found
```

### Unterminated strings

<!-- test: unterminated-squote-eof -->
```maxon
let x = 'hello
```
```maxoncstderr
error E1002: specs/lexer-edge-cases/unterminated-squote-eof.maxon:2:9: Unterminated string literal
error E3001: No 'main' function found
```

<!-- test: unterminated-dquote-eof -->
```maxon
let x = "hello
```
```maxoncstderr
error E1002: specs/lexer-edge-cases/unterminated-dquote-eof.maxon:2:9: Unterminated string literal
error E3001: No 'main' function found
```

<!-- test: a-single-quoted-string-ends-at-its-line -->
A string of either quote ends at its line: the line break leaves it unterminated, at its opening quote, and
a newline in a string is written `\n`.
```maxon
let x = 'hel
lo'
```
```maxoncstderr
error E1002: <fragment>:2:9: Unterminated string literal
error E3001: No 'main' function found
```

<!-- test: unterminated-escape-eof -->
```maxon
let x = "hello\
```
```maxoncstderr
error E1002: specs/lexer-edge-cases/unterminated-escape-eof.maxon:2:9: Unterminated string literal
error E3001: No 'main' function found
```

<!-- test: empty-squote-string -->
```maxon
let x = ''

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2016: specs/lexer-edge-cases/empty-squote-string.maxon:2:9: invalid character literal: a character literal must contain exactly one character
```

<!-- test: empty-dquote-string -->
```maxon
let x = ""
```
```maxoncstderr
error E3001: No 'main' function found
```

### Numbers at EOF

<!-- test: integer-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

42
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '42'
```

<!-- test: hex-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0xFF
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '0xFF'
```

<!-- test: binary-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0b1010
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '0b1010'
```

<!-- test: octal-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0o77
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '0o77'
```

<!-- test: float-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

3.14
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '3.14'
```

<!-- test: float-exponent-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

1e10
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '1'
```

<!-- test: number-underscore-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

1_000
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '1_000'
```

<!-- test: bare-hex-prefix-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0x
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/bare-hex-prefix-eof.maxon:6:1: incomplete integer
```

### Comments at EOF

<!-- test: line-comment-eof -->
```maxon
// comment
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: unterminated-block-comment -->
```maxon
/* no close

```
```maxoncstderr
error E1007: specs/lexer-edge-cases/unterminated-block-comment.maxon:2:1: Unterminated block comment
```

<!-- test: block-comment-multiline -->
```maxon
/* a
b */
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: empty-block-comment -->
```maxon
/**/
```
```maxoncstderr
error E3001: No 'main' function found
```

### Operators at EOF

<!-- test: two-char-operator-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

==
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '=='
```

<!-- test: single-equals-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

=
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '='
```

<!-- test: single-bang-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

!
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/single-bang-eof.maxon:6:1: unexpected character '!'
```

<!-- test: single-slash-eof -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

/
```
```maxoncstderr
error E2010: <fragment>:6:1: Expected a declaration but got '/'
```

### Line endings

<!-- test: crlf-handling -->
```maxon
let x = 1

let y = 2
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: bare-cr-handling -->
```maxon
let x = 1

let y = 2
```
```maxoncstderr
error E3001: No 'main' function found
```

### Stray characters

<!-- test: stray-question-mark-after-type -->
```maxon
function f(a Count ?, b Count)
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-after-type.maxon:2:20: unexpected character '?'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-question-mark-after-expression -->
```maxon
let x = 5 ?
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-after-expression.maxon:2:11: unexpected character '?'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-question-mark-before-more-source -->
```maxon
let x = 5 ?

let y = 6
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-before-more-source.maxon:2:11: unexpected character '?'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-question-mark-in-interpolation -->
```maxon
let s = "n{5 ?}"
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-in-interpolation.maxon:2:14: unexpected character '?'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-question-mark-in-function-body -->
```maxon
function main() returns ExitCode
	let x = 1 ?
	return x
end 'main'
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-in-function-body.maxon:3:12: unexpected character '?'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-semicolon -->
```maxon
let x = 1 ;
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-semicolon.maxon:2:11: unexpected character ';'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-pipe -->
```maxon
let x = a | b
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-pipe.maxon:2:11: unexpected character '|'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-ampersand -->
```maxon
let x = a & & b
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-ampersand.maxon:2:11: unexpected character '&'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-dollar -->
```maxon
let x = $ y
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-dollar.maxon:2:9: unexpected character '$'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-percent -->
```maxon
let x = 7 % 2
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-percent.maxon:2:11: unexpected character '%'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-tilde -->
```maxon
let x = ~ 1
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-tilde.maxon:2:9: unexpected character '~'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-caret -->
```maxon
let x = 1 ^ 2
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-caret.maxon:2:11: unexpected character '^'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-backtick -->
```maxon
let x = ` y `
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-backtick.maxon:2:9: unexpected character '`'; remove it, or move it into a string literal or a comment
error E3001: No 'main' function found
```

<!-- test: stray-non-ascii-letter -->
```maxon
let x = é
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-non-ascii-letter.maxon:2:9: unexpected character 'é': a name is ASCII letters, digits and '_', and any other character goes only in a comment or a string literal
error E3001: No 'main' function found
```

<!-- test: stray-curly-quote -->
```maxon
let x = “ hello ”
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-curly-quote.maxon:2:9: unexpected character '“': a name is ASCII letters, digits and '_', and any other character goes only in a comment or a string literal
error E3001: No 'main' function found
```

<!-- test: question-mark-is-text-in-strings-and-comments -->
```maxon
// is this a comment?
/* or a block comment? */
function main() returns ExitCode
	let q = "why?"
	let c = '?'
	print("{q}{c}\n")
	return 0
end 'main'
```
```stdout
why??
```
```exitcode
0
```

<!-- test: byte-order-mark-at-start-is-accepted -->
```maxon
// --- file: main.maxon
﻿function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: stray-byte-order-mark-mid-file -->
```maxon
function main() returns ExitCode
	﻿ return 0
end 'main'
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-byte-order-mark-mid-file.maxon:3:2: unexpected character '﻿': a name is ASCII letters, digits and '_', and any other character goes only in a comment or a string literal
```
