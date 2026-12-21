---
feature: managed-list-chain-surface
status: stable
keywords: [array, set, overwrite, ownership, leak]
category: collections
---

# Overwriting an element releases the one it replaced

## Documentation

`set(index, value:)` on an `Array` replaces an element and releases the one it displaced, so an array of heap `String`s holds
one live string per slot however often a slot is overwritten.

The program here uses a **heap `String`** element. That is not decoration: an `int` version of these programs prints `0`
for a use-after-free and balances no reference count at all, so it would hide most of the ownership defects a replacement can
have. The leak gate (exit 101) reports one that is missed.

## Tests

<!-- test: setting-an-element-releases-the-one-it-replaced -->
The leak direction of an overwrite, and the reason it needs a loop: a single overwrite that forgets to
release the displaced element still prints the right answer. Sixteen do too — and end at **101**.
```maxon
typealias Strings = Array with String

function main() returns ExitCode
	var items = Strings.create(0)
	items.push("the first element, long enough to be a real allocation")
	for _ in 0 upto 16 'churn'
		items.set(0, value: "a replacement element, long enough to be a real allocation")
	end 'churn'
	let h = items.get(0)
	print("{h}\n")
	print("{items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a replacement element, long enough to be a real allocation
1
```
