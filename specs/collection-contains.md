---
feature: collection-contains
status: stable
keywords: [contains, collection, search, element, subsequence]
category: stdlib
---

## Documentation

# Contains

`contains(element)` answers membership, `containsSequence(sequence)` answers contiguous subsequences of an array, and `containsCharacter(character)` answers a Character search of a String.

### Single Element (Collection)

Checks if a collection contains a specific element. Requires the element type to be `Equatable`.

```text
let numbers = [1, 2, 3, 4, 5]
numbers.contains(3)    // true
numbers.contains(99)   // false

let s = "hello"
s.containsCharacter('l')   // true (Character search)
```

### Subsequence (Collection)

Checks if a collection contains another collection as a contiguous subsequence.

```text
let arr = [1, 2, 3, 4, 5]
arr.containsSequence([2, 3, 4])   // true
arr.containsSequence([1, 3])      // false (not contiguous)

let s = "hello world"
s.contains("lo wo")                 // true (substring search)
```

## Tests

### Single Element

<!-- test: array-int-found -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30, 40, 50]
	if arr.contains(30) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-int-not-found -->
<!-- skip: language difference: the bare numbers of an array or map literal keep their range as the element type of that one literal (README, Where it differs from Maxon: Array and map literals) -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	if arr.contains(99) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-string-found -->
```maxon
function main() returns ExitCode
	let arr = ["apple", "banana", "cherry"]
	if arr.contains("banana") 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-string-not-found -->
```maxon
function main() returns ExitCode
	let arr = ["apple", "banana", "cherry"]
	if arr.contains("grape") 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: string-char-found -->
```maxon
function main() returns ExitCode
	let s = "hello world"
	if s.containsCharacter('o') 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-char-not-found -->
```maxon
function main() returns ExitCode
	let s = "hello world"
	if s.containsCharacter('z') 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-empty -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	let arr = IntArray.create(0)
	if arr.contains(1) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-first-element -->
```maxon
function main() returns ExitCode
	let arr = [5, 10, 15]
	if arr.contains(5) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-last-element -->
```maxon
function main() returns ExitCode
	let arr = [5, 10, 15]
	if arr.contains(15) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: set-contains -->
<!-- skip: language difference: the bare numbers of an array or map literal keep their range as the element type of that one literal (README, Where it differs from Maxon: Array and map literals) -->
```maxon
function main() returns ExitCode
	let s = Set from [1, 2, 3, 4, 5]
	if s.contains(3) 'check'
		print("found\n")
	end 'check'
	if s.contains(99) 'check2'
		print("not found\n")
	end 'check2'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
found
```

### Subsequence

<!-- test: array-subsequence-found -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3, 4, 5]
	if arr.containsSequence([2, 3, 4]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-subsequence-not-found -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3, 4, 5]
	if arr.containsSequence([1, 3]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-subsequence-at-start -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3, 4, 5]
	if arr.containsSequence([1, 2]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-subsequence-at-end -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3, 4, 5]
	if arr.containsSequence([4, 5]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-subsequence-longer-than-array -->
<!-- skip: language difference: the bare numbers of an array or map literal keep their range as the element type of that one literal (README, Where it differs from Maxon: Array and map literals) -->
```maxon
function main() returns ExitCode
	let arr = [1, 2]
	if arr.containsSequence([1, 2, 3]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-subsequence-empty-array-nonempty-sequence -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	let arr = IntArray.create(0)
	if arr.containsSequence([1]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-subsequence-equal-length-match -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3]
	if arr.containsSequence([1, 2, 3]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-subsequence-equal-length-mismatch -->
<!-- skip: language difference: the bare numbers of an array or map literal keep their range as the element type of that one literal (README, Where it differs from Maxon: Array and map literals) -->
```maxon
function main() returns ExitCode
	let arr = [1, 2, 3]
	if arr.containsSequence([1, 2, 4]) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: array-subsequence-empty-sequence -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	let arr = IntArray from [1, 2]
	let none = IntArray.create(0)
	if arr.containsSequence(none) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-substring-found -->
```maxon
function main() returns ExitCode
	let s = "hello world"
	if s.contains("lo wo") 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-substring-not-found -->
```maxon
function main() returns ExitCode
	let s = "hello world"
	if s.contains("xyz") 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

