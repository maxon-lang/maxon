---
feature: lexer-edge-cases
status: stable
keywords: [lexer, cursor, eof, edge-case]
category: diagnostics
---

# Lexer Edge Cases

## Documentation

Tests for lexer behavior at source boundaries: empty source, tokens at EOF, unterminated strings and comments, and special characters.

## Tests

### Empty and minimal source

<!-- test: single-char-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

x
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/single-char-eof.maxon:6:1: Expected function declaration, got 'x'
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
```

<!-- test: unterminated-dquote-eof -->
```maxon
let x = "hello
```
```maxoncstderr
error E1002: specs/lexer-edge-cases/unterminated-dquote-eof.maxon:2:9: Unterminated string literal
```

<!-- test: string-with-newline -->
<!-- skip: language difference: a single-quoted string ends at its line, where maxon's holds the line break (docs/DIFFERENCES.md: A single-quoted string ends at its line) -->
```maxon
let x = 'hel

lo '
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: string-with-newline-in-a-body -->
<!-- skip: language difference: a single-quoted string ends at its line, where maxon's holds the line break (docs/DIFFERENCES.md: A single-quoted string ends at its line) -->
```maxon
function main() returns ExitCode
	let x = 'hel
lo '
	print("[{x}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hel
lo]
```

<!-- test: unterminated-escape-eof -->
```maxon
let x = "hello\
```
```maxoncstderr
error E1002: specs/lexer-edge-cases/unterminated-escape-eof.maxon:2:9: Unterminated string literal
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
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

42
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/integer-eof.maxon:6:1: Expected function declaration, got '42'
```

<!-- test: hex-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0xFF
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/hex-eof.maxon:6:1: Expected function declaration, got '0xFF'
```

<!-- test: binary-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0b1010
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/binary-eof.maxon:6:1: Expected function declaration, got '0b1010'
```

<!-- test: octal-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

0o77
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/octal-eof.maxon:6:1: Expected function declaration, got '0o77'
```

<!-- test: float-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

3.14
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/float-eof.maxon:6:1: Expected function declaration, got '3.14'
```

<!-- test: float-exponent-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

1 e10
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/float-exponent-eof.maxon:6:1: Expected function declaration, got '1'
```

<!-- test: number-underscore-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

1_000
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/number-underscore-eof.maxon:6:1: Expected function declaration, got '1_000'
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
// a
// b
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: empty-block-comment -->
```maxon
//
```
```maxoncstderr
error E3001: No 'main' function found
```

### Operators at EOF

<!-- test: two-char-operator-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

==
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/two-char-operator-eof.maxon:6:1: Expected function declaration, got '=='
```

<!-- test: single-equals-eof -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

=
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/single-equals-eof.maxon:6:1: Expected function declaration, got '='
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
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
function main() returns ExitCode
	return 0
end 'main'

/
```
```maxoncstderr
error E2001: specs/lexer-edge-cases/single-slash-eof.maxon:6:1: Expected function declaration, got '/'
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
```

<!-- test: stray-question-mark-after-expression -->
```maxon
let x = 5 ?
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-after-expression.maxon:2:11: unexpected character '?'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-question-mark-before-more-source -->
```maxon
let x = 5 ?

let y = 6
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-before-more-source.maxon:2:11: unexpected character '?'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-question-mark-in-interpolation -->
```maxon
let s = "n{5 ?}"
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-question-mark-in-interpolation.maxon:2:14: unexpected character '?'; remove it, or move it into a string literal or a comment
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
```

<!-- test: stray-pipe -->
```maxon
let x = a | b
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-pipe.maxon:2:11: unexpected character '|'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-ampersand -->
```maxon
let x = a & & b
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-ampersand.maxon:2:11: unexpected character '&'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-dollar -->
```maxon
let x = $ y
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-dollar.maxon:2:9: unexpected character '$'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-percent -->
```maxon
let x = 7 % 2
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-percent.maxon:2:11: unexpected character '%'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-tilde -->
```maxon
let x = ~ 1
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-tilde.maxon:2:9: unexpected character '~'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-caret -->
```maxon
let x = 1 ^ 2
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-caret.maxon:2:11: unexpected character '^'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-backtick -->
```maxon
let x = ` y `
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-backtick.maxon:2:9: unexpected character '`'; remove it, or move it into a string literal or a comment
```

<!-- test: stray-non-ascii-letter -->
```maxon
let x = é
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-non-ascii-letter.maxon:2:9: unexpected character 'é': a name is ASCII letters, digits and '_', and any other character goes only in a comment or a string literal
```

<!-- test: stray-curly-quote -->
```maxon
let x = “ hello ”
```
```maxoncstderr
error E1010: specs/lexer-edge-cases/stray-curly-quote.maxon:2:9: unexpected character '“': a name is ASCII letters, digits and '_', and any other character goes only in a comment or a string literal
```

<!-- test: question-mark-is-text-in-strings-and-comments -->
```maxon
// is this a comment?
// or a block comment?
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
