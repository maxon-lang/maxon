---
feature: redundant-contains-get-module-storage
status: stable
keywords: contains, get, global, module-storage, mutability
category: language
---
# `contains` Then `get` Over Module Storage

## Documentation

`if x.contains(k)` followed by `try x.get(k)` on the same path is two lookups where `if let v = try x.get(k)` does one.
The compiler does not check that style rule, so the program is accepted whatever the receiver and the key are.

**A top-level `let` key is accepted.** A top-level `let` is read-only data, so a key that is a top-level `let` cannot
be rewritten between the two lookups, and the two lookups find the same entry.

## Tests

<!-- test: a-let-global-key-after-contains-is-accepted -->
The receiver is a parameter and the key is a top-level `let`. A `contains` before a `get` of the same key is two
lookups, and the program is accepted all the same.
```maxon
typealias StrMap = Map with (String, String)

let KEY = "a"

function probe(t StrMap) returns ExitCode
	if t.contains(KEY) 'has'
		print(try t.get(KEY) otherwise "?")
	end 'has'
	return 0
end 'probe'

function main() returns ExitCode
	var m = StrMap.create()
	try m.insert(KEY, value: "found") otherwise panic("key exists")
	return probe(m)
end 'main'
```
```stdout
found
```
```exitcode
0
```
