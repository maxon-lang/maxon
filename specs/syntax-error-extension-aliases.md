---
feature: syntax-error-extension-aliases
status: stable
keywords: [syntax error, extension, typealias, recovery, E3195]
category: diagnostics
---

# Aliases of an extension whose target is missing

## Documentation

A missing extension target can leave a member alias without an owner. A use of that name in the same module
can then find a library alias instead. An error that depends on that lookup follows from the missing target.
A different name and a use in another module still report their own errors.

## Tests

<!-- test: error.recovery-an-unnamed-extension-loses-an-alias -->
```maxon
extension Array
	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

extension (
	typealias ElementArray = Array with ExitCode
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/syntax-error-extension-aliases/error.recovery-an-unnamed-extension-loses-an-alias.maxon:8:11: Expected 'export', 'int' or a name but got '('
```

<!-- test: error.recovery-a-different-lost-alias-does-not-hide-a-library-mistake -->
```maxon
extension Array
	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

extension (
	typealias SomethingElse = Array with ExitCode
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/syntax-error-extension-aliases/error.recovery-a-different-lost-alias-does-not-hide-a-library-mistake.maxon:4:20: 'ElementArray.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
error E2010: specs/syntax-error-extension-aliases/error.recovery-a-different-lost-alias-does-not-hide-a-library-mistake.maxon:8:11: Expected 'export', 'int' or a name but got '('
```

<!-- test: error.recovery-a-whole-extension-keeps-the-library-mistake -->
```maxon
extension Array
	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/syntax-error-extension-aliases/error.recovery-a-whole-extension-keeps-the-library-mistake.maxon:4:20: 'ElementArray.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
```

<!-- test: error.recovery-another-module-keeps-the-library-mistake -->
```maxon
// --- file: x/x.maxon
extension (
	typealias ElementArray = Array with ExitCode
end 'Array'

// --- file: main.maxon
extension Array
	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/syntax-error-extension-aliases/error.recovery-another-module-keeps-the-library-mistake.maxon:10:20: 'ElementArray.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
error E2010: x/specs/syntax-error-extension-aliases/error.recovery-another-module-keeps-the-library-mistake.maxon:3:11: Expected 'export', 'int' or a name but got '('
```

<!-- test: error.recovery-an-unreadable-member-may-have-given-the-alias -->
```maxon
extension Array
	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

extension (
	typealias (
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/syntax-error-extension-aliases/error.recovery-an-unreadable-member-may-have-given-the-alias.maxon:8:11: Expected 'export', 'int' or a name but got '('
```

<!-- test: error.recovery-a-declared-member-keeps-its-own-error -->
```maxon
extension Array
	typealias ElementArray = Array with Element

	function run()
		_ = ElementArray.create()
	end 'run'
end 'Array'

extension (
	typealias ElementArray = Array with ExitCode
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/syntax-error-extension-aliases/error.recovery-a-declared-member-keeps-its-own-error.maxon:6:20: 'ElementArray.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
error E2010: specs/syntax-error-extension-aliases/error.recovery-a-declared-member-keeps-its-own-error.maxon:10:11: Expected 'export', 'int' or a name but got '('
```
