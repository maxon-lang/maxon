---
feature: forward-param-field-borrow
status: stable
keywords: [clone, forward, try, self, field, memory, leak]
category: memory-safety
---

# Forwarding an Element Read From a Field Through a Try-Wrapper

## Documentation

A method that returns an element of a container its receiver holds returns a clone (`return t.clone()`): the container
keeps its element and the caller owns the copy, so a method that returns the result of such a call forwards an owned
value and nothing is shared. A wrapper written `return try consume()` hands its caller exactly what `consume` returned, once
per call, and the program neither drops a forwarded value twice nor leaves one behind.

This test builds a lexer-like type over an `Array` field read through an index field, forwards the clone `consume()`
returns through a `consumeExpecting` try-wrapper called in a loop, and sums the tokens' fields: the program exits with the
sum mod 256 (`903 mod 256 = 135`).

## Tests

<!-- test: forward-param-field-borrow -->
A result a method reads out of a field of its receiver is a clone, an owned value, so a try-wrapper that forwards it hands the caller that value: `consumeExpecting` returns what `consume` returns, once per call, and no token is dropped twice or left behind.
```maxon
typealias Integer = int(i64.min to i64.max)

enum IterErr implements Error
	stop
end 'IterErr'

type Tok
	export var line as Integer

	static function make(l Integer) returns Tok
		return Self{line: l}
	end 'make'
end 'Tok'

typealias TokBuf = Array with Tok

type Lex
	var toks as TokBuf
	var pos as ElementIndex
	var counter as Integer

	static function create() returns Self
		var toks = TokBuf.create(0)
		for i in 0 upto 200 'fill'
			toks.push(Tok.make(i))
		end 'fill'
		return Self{toks: toks, pos: 0, counter: 0}
	end 'create'

	function consume(mutates self) returns Tok throws IterErr
		counter = try counter + 1 otherwise panic("out of range")
		counter = try counter + 2 otherwise panic("out of range")
		counter = try counter + 3 otherwise panic("out of range")
		counter = try counter + 4 otherwise panic("out of range")
		counter = try counter + 5 otherwise panic("out of range")
		counter = try counter + 6 otherwise panic("out of range")
		counter = try counter + 7 otherwise panic("out of range")
		counter = try counter + 8 otherwise panic("out of range")
		counter = try counter + 9 otherwise panic("out of range")
		counter = try counter + 10 otherwise panic("out of range")
		let t = try toks.get(pos) otherwise throw IterErr.stop
		pos = try pos + 1 otherwise panic("out of range")
		return t.clone()
	end 'consume'

	function consumeExpecting(mutates self, tag Integer) returns Tok throws IterErr
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		counter = try counter + tag otherwise panic("out of range")
		return try consume()
	end 'consumeExpecting'
end 'Lex'

function run() returns Integer throws IterErr
	var lex = Lex.create()
	var sum = 0 as Integer
	for _ in 0 upto 40 'loop'
		let a = try lex.consumeExpecting(1)
		sum = try sum + a.line otherwise panic("out of range")
	end 'loop'
	let b = try lex.consumeExpecting(2)
	let c = try lex.consumeExpecting(3)
	let d = try lex.consumeExpecting(4)
	sum = try sum + b.line + c.line + d.line otherwise panic("out of range")
	return sum
end 'run'

function main() returns ExitCode
	let s = try run() otherwise 0
	return try (s mod 256) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
135
```
