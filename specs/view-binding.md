---
feature: view-binding
keywords: [view, let, binding, alias, await, E2013, E3102, E3207]
category: semantics
---

# `view` Is Not a Keyword

## Documentation

`view` begins no binding: `view x = e` is a parse error, as any stray word in that position is. A name bound by `let` is
never reassigned (`E2013`), and data written through another name, including by another coroutine across an `await`, is
seen through it. Writing through a `let`, storing it, handing it to a parameter, returning it and capturing it in a closure
are all legal.

A `let` of a record local moves it (`E3102` where the local is returned afterwards). Sending a `let` to a service is `E3207`
where the message takes `immutable` data and `E3200` where it takes `isolated` data.

`view` is an ordinary name: it stays usable as a variable or parameter name.

## Tests

<!-- test: view-binding.a-let-sees-a-write-through-the-var-it-names -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
`v` names the record `h.box` holds, so the write through `h` is read back through `v`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Box.create(1))
	let v = h.box
	h.box.n = 5
	print("{v.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: view-binding.view-is-an-ordinary-name-elsewhere -->
`view` followed by `=` or used as a parameter name is an identifier.

```maxon
typealias Count = int(0 to 1000)

function next(view Count) returns Count
	return try view + 1 otherwise panic("out of range")
end 'next'

function main() returns ExitCode
	var view = 3 as Count
	view = view + 1
	print("{next(view)}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: view-binding.a-let-live-across-an-await-sees-the-coroutines-write -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
The coroutine `bump` writes the record `v` names while `main` waits, and the read after the `await` sees it.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function bump(box Box) returns Count
	sleep(1)
	box.n = 5
	return 1
end 'bump'

function main() returns ExitCode
	let holder = Holder.create(Box.create(1))
	let v = holder.box
	let task = async bump(holder.box)
	let r = await task
	print("{v.n} {r}\n")
	return 0
end 'main'
```
```stdout
5 1
```
```exitcode
0
```

<!-- test: view-binding.a-write-through-a-let-is-legal -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
A `let` may be written through; the write lands in the record `h.box` names.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Box.create(1))
	h.box.n = 3
	let v = h.box
	v.n = 2
	print("{h.box.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: view-binding.a-let-stored-into-a-field-or-pushed-is-legal -->
A `let` may be stored into a `var` field and pushed onto an array.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	var other = Holder.create(Box.create(2))
	var boxes = Boxes.create(0)
	h.box.n = 3
	let v = h.box
	other.box = v.clone()
	boxes.push(v)
	print("{other.box.n} {boxes.count()}\n")
	return 0
end 'main'
```
```stdout
3 1
```
```exitcode
0
```

<!-- test: view-binding.a-let-passed-to-a-parameter-that-is-kept-is-legal -->
`stash` keeps its parameter in an array, and a `let` may be handed to it.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function stash(b Box, mutates kept Boxes)
	kept.push(b.clone())
end 'stash'

function main() returns ExitCode
	var kept = Boxes.create(0)
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	let v = h.box
	stash(v, kept: kept)
	print("{kept.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: view-binding.a-returned-let-is-legal -->
A `let` may be returned.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function first(h Holder) returns Box
	let v = h.box.clone()
	return v
end 'first'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	print("{first(h).n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: view-binding.a-let-returned-through-a-call-that-hands-it-back-is-legal -->
`pick` returns its argument, and the result may be returned.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function pick(b Box) returns Box
	return b.clone()
end 'pick'

function first(h Holder) returns Box
	let v = h.box.clone()
	return pick(v)
end 'first'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	print("{first(h).n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: view-binding.a-let-handed-to-a-function-that-writes-its-parameter-is-legal -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
`bump` writes its parameter, and a `let` may be handed to it.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function bump(b Box)
	b.n = 9
end 'bump'

function main() returns ExitCode
	let h = Holder.create(Box.create(1))
	h.box.n = 3
	let v = h.box
	bump(v)
	print("{h.box.n}\n")
	return 0
end 'main'
```
```stdout
9
```
```exitcode
0
```

<!-- test: view-binding.a-let-stored-into-a-let-field-is-legal -->
A `let` may be stored into a `let` field.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

type Pin
	let box as Box

	static function over(h Holder) returns Self
		let v = h.box.clone()
		return Self{box: v}
	end 'over'

	function value() returns Count
		return self.box.n
	end 'value'
end 'Pin'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	let pin = Pin.over(h)
	print("{pin.value()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: view-binding.a-let-captured-in-a-closure-is-legal -->
A closure may capture a `let`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	let v = h.box
	let f = function() gives v.n
	print("{f()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: view-binding.a-let-of-a-number-captured-in-a-closure-is-accepted -->
A number has no capability: the closure captures a copy of it, so a `let` of one may be captured.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Box.create(1))
	h.box.n = 3
	let n = h.box.n
	let g = function() gives try n + 1 otherwise panic("out of range")
	print("{g()}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: view-binding.error.a-let-sent-to-a-service-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
A `let` names data its own green thread may write, so it is mutable data of its region: it cannot be frozen for a
message that takes `immutable` data, and it cannot be given away to one that takes `isolated` data.

```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(p frozen with Box) returns Integer
		self.seen = self.seen + 1
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var holder = Holder.create(Box.create(7))
	holder.box.n = 8
	let v = holder.box
	let r = try await h.keep(v) otherwise 0
	return r as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:36:27: 'keep' takes `immutable` 'p'; 'v' is mutable. Freeze it first
```

<!-- test: view-binding.error.a-heap-annotated-view-is-refused -->
<!-- skip: language difference: maxon's @heap, which puts a binding's record on the heap, is not taken, since every record is a box and where a value lies is the compiler's choice, so no attribute stands on a binding and maxon's refusals of @heap are not made (docs/DIFFERENCES.md: maxon's @heap is not taken) -->
`@heap` places a binding's own record on the heap, and must be followed by `var` or `let`, not `view`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	view b = Box.create(1)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2001: <fragment>:13:2: @heap must be followed by 'var' or 'let'
```

<!-- test: view-binding.error.a-view-field-is-refused -->
A `view` field is not a declaration: `view` is no keyword.

```maxon
typealias Count = int(0 to 1000)

type Box
	view n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(1)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/view-binding/view-binding.error.a-view-field-is-refused.maxon:5:2: Expected '@', 'export', 'function', 'let', 'public', 'static', 'typealias' or 'var' but got 'view'
```

<!-- test: view-binding.error.a-module-level-view-is-refused -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
A module-level `view` is not a declaration: `view` is no keyword.

```maxon
typealias Count = int(0 to 1000)

view limit = 3 as Count

function main() returns ExitCode
	print("{limit}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2001: <fragment>:4:1: Expected function declaration, got 'view'
error E2004: <fragment>:7:10: Undefined variable 'limit'
```

<!-- test: view-binding.error.a-view-in-an-extension-body-is-refused -->
An extension body declares members, and `view` begins none.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

extension Box
	view k = 1 as Count
end 'Box'

function main() returns ExitCode
	let b = Box.create(1)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/view-binding/view-binding.error.a-view-in-an-extension-body-is-refused.maxon:13:2: Expected '@', 'export', 'function', 'public', 'static' or 'typealias' but got 'view'
```

<!-- test: view-binding.error.a-let-of-a-record-local-moves-it -->
`let w = b` moves the record local `b`, so returning `b` afterwards is refused.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function relay() returns Box
	var b = Box.create(1)
	b.n = 2
	let w = b
	print("{w.n}\n")
	return b
end 'relay'

function main() returns ExitCode
	print("{relay().n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/view-binding/view-binding.error.a-let-of-a-record-local-moves-it.maxon:17:9: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: view-binding.error.reassigning-a-let-is-refused -->
A `let`'s name is never reassigned.

```maxon
typealias Count = int(0 to 1000)

function main() returns ExitCode
	let n = 1 as Count
	n = 2
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:6:2: 'n' is a let and cannot be reassigned
```

<!-- test: view-binding.error.a-view-binding-in-a-function-is-refused -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
A local `view` is not a declaration: `view` is no keyword, so the line is refused as any stray word is.

```maxon
typealias Count = int(0 to 1000)

function main() returns ExitCode
	view n = 1 as Count
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2001: <fragment>:5:2: unexpected token: 'view'
```
