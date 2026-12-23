---
feature: recovered-type-names
status: experimental
keywords: [diagnostics, types, interfaces]
category: type-system
---

# Recovering a concrete type from an interface

## Documentation

A cast from `api.View` to `app.View` can fail because the interface may hold another implementation.

## Tests

<!-- test: error.names-both-types-in-a-cast-that-needs-try -->
```maxon
// --- file: api/api.maxon
export interface View
	function size() returns Count
end 'View'

// --- file: app/main.maxon
type View implements api.View
	function size() returns Count
		return 0
	end 'size'
end 'View'

function recover(value api.View) returns View
	return value as View
end 'recover'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: app/<fragment>:15:15: the value of 'api.View' may hold a value of another type than 'app.View', and then the cast fails with CastError.otherType; handle the failure with 'try'
```
