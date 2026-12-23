---
feature: bound-type-names
status: experimental
keywords: [interface, diagnostics, generic]
category: type-system
---

# A type argument shares a name with its bound

## Documentation

When a type argument and its required interface have the same name, the diagnostic names the module that distinguishes them.

## Tests

<!-- test: error.comparing-types-a-bound-and-its-argument -->
```maxon
// --- file: remote/lib.maxon
export interface View
	function size() returns Count
end 'View'

// --- file: main.maxon
type View
	var count as Count

	static function new() returns Self
		return Self{count: 0}
	end 'new'
end 'View'

function measure(v T) uses T returns Count where T implements remote.View
	return v.size()
end 'measure'

function main() returns ExitCode
	_ = measure(View.new())
	return 0
end 'main'
```
```maxoncstderr
error E3017: <fragment>:21:6: 'View' must be remote.View for 'T': declare 'type View implements remote.View' and add the method(s) size
```
