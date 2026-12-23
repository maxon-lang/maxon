---
feature: ambiguous-requirement-names
status: experimental
keywords: [interface, diagnostics, signature]
category: type-system
---

# Two requirements with the same method name

## Documentation

An ambiguous call names both requirements and distinguishes the two types their signatures mention.

## Tests

<!-- test: error.inherited-methods-report-the-two-counts -->
```maxon
typealias Count = int(0 to 9)

interface Base
	function label() returns stdlib.Count
end 'Base'

interface Derived extends Base
	function label() returns Count
end 'Derived'

function useLabel(d Derived)
	_ = d.label()
end 'useLabel'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3114: <fragment>:13:8: 'label' is required by both Derived.label() returns Count and Base.label() returns stdlib.Count, and a call through a value of 'Derived' runs one of them; rename one requirement
```

<!-- test: error.comparing-types-two-bound-requirements -->
```maxon
// --- file: remote/lib.maxon
export type Part
	var value as Count
end 'Part'

// --- file: main.maxon
type Part
	var value as Count
end 'Part'

interface Base uses T
	function label() returns T
end 'Base'

interface Derived uses T extends Base with remote.Part
	function label() returns T
end 'Derived'

function useLabel(d Derived with Part)
	_ = d.label()
end 'useLabel'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3114: <fragment>:21:8: 'label' is required by both Derived.label() returns Part and Base.label() returns remote.Part, and a call through a value of 'Derived with Part' runs one of them; rename one requirement
```
