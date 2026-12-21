---
feature: cross-block-method-receiver
status: stable
keywords: [method, receiver, statement, branch, merge, var]
category: control-flow
---

# Method-Call Receivers Across a Block Boundary

## Documentation

A `var` reassigned inside an `if` arm names, after the merge, the value of whichever path was taken: the read is the
same read wherever it stands, and a value is always defined on every path that reaches it.

A receiver is a read like any other, and it takes that one path whether it stands in expression position
(`arr.count()` inside a `return`) or in statement position (`arr.reserve(4)` on its own line). The two positions
cannot disagree: a statement call on a variable reassigned in an arm lands on the value the taken path produced.

A variable whose DECLARATION lives inside an arm is a different question, and it is refused before any of the above
applies: after the merge the name has no binding at all.

## Tests

<!-- test: struct-method-statement-after-if-merge -->
A managed `var` reassigned inside an `if` arm, then a method-call STATEMENT on it
after the merge. The receiver resolves to the merge block's argument, so the call
lands on whichever array the taken path produced.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function build(n Integer) returns Integer
	var arr = IntArray.create(0)
	if n > 1 'grow'
		arr = IntArray.create(0)
	end 'grow'
	arr.reserve(4)
	return arr.count()
end 'build'

function main() returns ExitCode
	print("{build(5)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: user-method-statement-after-if-merge -->
The same shape with a USER type and a method that neither mutates nor takes its
receiver by reference — it only prints. The printed value must come from the
arm's assignment, proving the read resolves to the variable's current contents
and not to the value it held before the branch.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	var v as Integer

	function show()
		print("v={v}\n")
	end 'show'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

function main() returns ExitCode
	var b = Box.create(1)
	if 2 > 1 'grow'
		b = Box.create(7)
	end 'grow'
	b.show()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=7
```

<!-- test: builtin-method-statement-after-if-merge -->
<!-- tier: stdlib -->
The same shape over the library's buffer: a `__ManagedMemory` `var` reassigned inside an `if` arm, then
a method-call STATEMENT on it after the merge. The call lands on the buffer the taken path produced, and the
length it ends with is the one `setLength` gave.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias WordMemory = __ManagedMemory with Integer

function main() returns ExitCode
	var mm = try WordMemory.create(4, elementSize: 8) otherwise return 1
	if 2 > 1 'grow'
		mm = try WordMemory.create(8, elementSize: 8) otherwise return 2
	end 'grow'
	mm.setLength(3)
	return try mm.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: interface-method-statement-after-if-merge -->
The interface / type-parameter statement path. Dispatch goes through the
interface's method signature, so the receiver is re-read as a struct value at the
call site.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shower
	function show()
end 'Shower'

type Box implements Shower
	var v as Integer

	function show()
		print("v={v}\n")
	end 'show'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

function run(consumes s Shower, consumes again Shower)
	var t = s
	if 2 > 1 'grow'
		t = again
	end 'grow'
	t.show()
end 'run'

function main() returns ExitCode
	run(Box.create(3), again: Box.create(9))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=9
```

<!-- test: method-statement-after-continue-in-loop -->
A `continue` earlier in a loop body, with the reassignment and the receiver
statement inside the same body. The loop back-edge and the `continue` edge both
carry the variable as a block argument, so the receiver after the inner merge is
still one value.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function build(n Integer) returns Integer
	var arr = IntArray.create(0)
	var i = 0 as Integer
	while i < n 'loop'
		i = i + 1
		if i == 2 'skip'
			continue
		end 'skip'
		if n > 1 'grow'
			arr = IntArray.create(0)
		end 'grow'
		arr.reserve(4)
	end 'loop'
	return arr.count()
end 'build'

function main() returns ExitCode
	print("{build(5)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: method-expression-after-if-merge-boundary -->
The boundary control: the SAME reassignment, with the receiver read in EXPRESSION
position instead. It must agree with the statement form above — one resolution
path is the claim, and a disagreement between the two positions is what would
refute it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function build(n Integer) returns Integer
	var arr = IntArray.create(0)
	if n > 1 'grow'
		arr = IntArray.create(0)
	end 'grow'
	return arr.count()
end 'build'

function main() returns ExitCode
	print("{build(5)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: scalar-var-after-if-merge-boundary -->
The other boundary control: a SCALAR `var` reassigned in the arm and read after
the merge. A scalar has no method-call statement form, so this pins the plain
cross-block read the receiver cases build on.
```maxon
function main() returns ExitCode
	var x = 1 as FullRangeInt
	if 2 > 1 'grow'
		x = 2
	end 'grow'
	print("{x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error-receiver-declared-only-in-branch -->
The unsound direction, which must stay REFUSED. A receiver whose declaration
lives inside the arm has no binding after the merge, so the read is refused before
dominance is consulted — no relaxation of the cross-block read path can make this
program compile.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	if 2 > 1 'grow'
		var arr = IntArray.create(0)
		arr.reserve(4)
	end 'grow'
	arr.reserve(8)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/cross-block-method-receiver/error-receiver-declared-only-in-branch.maxon:11:2: Undefined variable 'arr'
```
