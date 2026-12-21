---
feature: set-string
keywords: [set, collection, hash, string, managed, ownership, drop]
category: collections
---

# Set with String keys (managed-element drop)

## Documentation

A `Set with String` OWNS its heap-`String` keys. A key is a value the set must release: on teardown the set frees every
live key, a duplicate insert drops the key it did not keep, a `remove` drops the stored key, and a
`Set from ["..."]` literal builds the set from the literal's keys. Under `--count-allocations` a key released twice
or never fails the run (a leak is exit 99).

`String.hash()` is `Hasher`'s seeded hash of the bytes and `String.equals` is content equality (`string-conformance`),
so a `String`-keyed set deduplicates by VALUE: two distinct `"a"` allocations are one member.

`Set with ByteArray` and struct keys, iteration, and `Map` are covered by their own specs.

## Tests

<!-- test: create-insert-count -->
Three distinct `String` keys inserted into a `.create()`d set: the count is 3, and every key is owned by the set and released at scope exit (the leak check stays green).
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	s.insert("carol")
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: insert-duplicate-no-leak -->
A duplicate `String` insert is a no-op on the count: the set keeps its existing key and releases the new one, so the run neither leaks the new key nor frees the stored key twice. Count stays 3.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	s.insert("carol")
	s.insert("bob")
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: contains-true -->
`contains` compares by String content, and its argument is only read: a fresh `"bob"` allocation is released at statement end while the stored `"bob"` stays owned by the set.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	if s.contains("bob") 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: contains-false -->
A key never inserted is absent; the argument is still released cleanly.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	if s.contains("dave") 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: remove-drops-stored-key -->
`remove` releases the stored key and decrements the count; its argument is only read. Three inserts, one remove: count 2. The removed key is freed once (by `remove`), the argument once (at statement end), and the two survivors once each (at scope exit).
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	s.insert("carol")
	let removed = s.remove("alice")
	if removed 'ok'
		return try s.count() as ExitCode otherwise panic("out of range")
	end 'ok'
	return 1
end 'main'
```
```exitcode
2
```

<!-- test: remove-then-contains -->
A removed key is no longer present.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	s.insert("bob")
	_ = s.remove("bob")
	if s.contains("bob") 'still'
		return 1
	end 'still'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: remove-nonexistent -->
Removing an absent key returns false and releases no stored key, only the argument.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	s.insert("alice")
	let removed = s.remove("zzz")
	if removed 'ok'
		return 1
	end 'ok'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: grow-with-managed-elements -->
Twenty distinct heap-`String` keys (interpolated, so each is a real allocation) force the set to grow past its initial table. Every key survives the growth, the count is exact, and each `contains` argument is released at statement end. All twenty are present and nothing leaks.
```maxon
typealias StrSet = Set with String

function main() returns ExitCode
	var s = StrSet.create()
	var i = 0 as FullRangeInt
	while i < 20 'fill'
		s.insert("k{i}")
		i = i + 1
	end 'fill'
	if s.count() != 20 'count'
		return 1
	end 'count'
	var j = 0 as FullRangeInt
	while j < 20 'check'
		if not s.contains("k{j}") 'missing'
			return 2
		end 'missing'
		j = j + 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: from-literal-distinct -->
`Set from ["..."]` builds a set from the literal's keys, and each key is owned by the set and released once. Three distinct keys give count 3.
```maxon
function main() returns ExitCode
	let s = Set from ["x", "y", "z"]
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: from-literal-dedup -->
The dedup case: `Set from ["a", "b", "a", "c"]` has a second `"a"`, a distinct allocation that duplicates the first by content, so the set releases it. Three unique members, and no key is released twice.
```maxon
function main() returns ExitCode
	let s = Set from ["a", "b", "a", "c"]
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: from-literal-contains -->
A `Set from ["..."]` value answers `contains` by content and owns its keys to scope exit.
```maxon
function main() returns ExitCode
	let s = Set from ["apple", "banana", "cherry"]
	if not s.contains("banana") 'miss'
		return 1
	end 'miss'
	if s.contains("durian") 'phantom'
		return 2
	end 'phantom'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: construct-drop-loop-no-leak -->
The standing leak probe: a `String`-keyed set built with two heap keys, checked, and DROPPED every iteration of a 100-iteration loop. Each iteration allocates two keys, the set owns them, and the scope-exit drop frees both. `acc` reaches 100 and the leak check stays green: a key missed by the drop would leak, and one dropped twice would fault.
```maxon
typealias StrSet = Set with String

typealias Counter = int(0 to 1000)

function main() returns ExitCode
	var i = 0 as Counter
	var acc = 0 as Counter
	while i < 100 'loop'
		var s = StrSet.create()
		s.insert("a{i}")
		s.insert("b{i}")
		if s.count() == 2 'ok'
			acc = try acc + 1 otherwise panic("out of range")
		end 'ok'
		i = i + 1
	end 'loop'
	if acc == 100 'all'
		return 0
	end 'all'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: duplicate-heap-key-loop-no-leak -->
The duplicate-drop probe under real allocations: a key inserted TWICE per iteration for 100 iterations. The first insert is stored, and the second duplicates it and is released by the insert. A leak (the duplicate never freed) or a double free (freed by the insert and again at scope exit) both fail the run. Count is 1; `acc` reaches 100.
```maxon
typealias StrSet = Set with String

typealias Counter = int(0 to 1000)

function main() returns ExitCode
	var i = 0 as Counter
	var acc = 0 as Counter
	while i < 100 'loop'
		var s = StrSet.create()
		s.insert("dup")
		s.insert("dup")
		if s.count() == 1 'ok'
			acc = try acc + 1 otherwise panic("out of range")
		end 'ok'
		i = i + 1
	end 'loop'
	if acc == 100 'all'
		return 0
	end 'all'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: remove-loop-no-leak -->
The remove probe under real allocations: a heap key inserted then removed every iteration for 100 iterations. Each iteration allocates the stored key (freed by `remove`) and the argument (freed at statement end); the set is then dropped empty. Neither a leak nor a double free; `acc` reaches 100.
```maxon
typealias StrSet = Set with String

typealias Counter = int(0 to 1000)

function main() returns ExitCode
	var i = 0 as Counter
	var acc = 0 as Counter
	while i < 100 'loop'
		var s = StrSet.create()
		s.insert("gone{i}")
		let removed = s.remove("gone{i}")
		if removed 'ok'
			if s.count() == 0 'empty'
				acc = try acc + 1 otherwise panic("out of range")
			end 'empty'
		end 'ok'
		i = i + 1
	end 'loop'
	if acc == 100 'all'
		return 0
	end 'all'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-set-filled-from-a-string-array-leaves-the-source-intact -->
A set filled by inserting a copy of each `String` of an array the program still holds: the array keeps its strings, and both are dropped once.
```maxon
typealias Names = Array with String

typealias NameSet = Set with String

function main() returns ExitCode
	var names = Names.create(0)
	names.push("alice")
	names.push("bob")
	names.push("alice")
	var s = NameSet.create()
	for name in names 'copy'
		s.insert(name.clone())
	end 'copy'
	print("{s.count()} {names.count()} {s.contains("bob")}\n")
	for name in names 'each'
		print("{name}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 3 true
alice
bob
alice
```

<!-- test: bare-from-a-string-array-call-result-is-refused -->
A bare `Set` head takes its element type from an array literal; the `String` array a call returns is refused (`E3005`).
```maxon
typealias Names = Array with String

function makeNames() returns Names
	var names = Names.create(0)
	names.push("x{1}")
	names.push("y")
	names.push("x{1}")
	return names
end 'makeNames'

function main() returns ExitCode
	let s = Set from makeNames()
	print("{s.count()} {s.contains("x1")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:19: 'Set from' takes an array literal: 'Set from [a, b]'
```

<!-- test: the-source-array-is-still-writable-after-a-set-is-filled-from-it -->
A set filled by inserting a copy of each `String` of an array holds keys of its own, so the source array may still be written while the set lives.
```maxon
typealias Names = Array with String

typealias NameSet = Set with String

function main() returns ExitCode
	var names = Names.create(0)
	names.push("alice")
	var s = NameSet.create()
	for name in names 'copy'
		s.insert(name.clone())
	end 'copy'
	names.push("bob")
	print("{s.count()} {names.count()} {s.contains("bob")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 false
```
