---
feature: client-key-signature
status: experimental
keywords: [interface, diagnostics, signature]
category: type-system
---

# A client key returns the library’s `Count`

## Documentation

`ClientKey.clientOf` expects `stdlib.Count`. A local typealias with the same name has a different declaration.

## Tests

<!-- test: error.client-key-reports-the-two-counts -->
```maxon
typealias Count = int(0 to 9)

service Api has stopPolicy Drain
	export function read() returns Count
		return 1
	end 'read'
end 'Api'

type ByClient implements ClientKey with Api.Message
	function clientOf(message Api.Message) returns Count
		return 2
	end 'clientOf'
end 'ByClient'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:10:6: Partial interface implementation: type 'ByClient' has 1 method(s) with wrong signature:
  - clientOf(message Api.Message) returns Count (expected clientOf(message Api.Message) returns stdlib.Count)
```

<!-- test: error.nested-signature-reports-the-two-counts -->
```maxon
typealias Count = int(0 to 9)

interface Source
	function visit(items Array with stdlib.Count) returns Array with stdlib.Count
end 'Source'

type Local implements Source
	function visit(items Array with Count) returns Array with Count
		return Array.create(0)
	end 'visit'
end 'Local'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:8:6: Partial interface implementation: type 'Local' has 1 method(s) with wrong signature:
  - visit(items Array with Count) returns Array with Count (expected visit(items Array with stdlib.Count) returns Array with stdlib.Count)
```
