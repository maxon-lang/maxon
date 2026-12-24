---
feature: services
status: experimental
keywords: [services, extensions, typealias]
category: concurrency
---

# Names of service members

## Documentation

The compiler declares `Worker.handle` and `Worker.owner` for a service named `Worker`.
A static member or nested type alias in the service or its extension must have a different name.
A field, an instance method or a message is reached through a value and may use either name.

## Tests

<!-- test: error.body-static-let-handle -->
```maxon
public service Worker has stopPolicy Drain
	public static let handle = 1
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.body-static-let-handle.maxon:3:20: Duplicate static let 'handle': `Worker.handle` is already a type the compiler declares for the service; give the static let a name of its own
```

<!-- test: error.generic-body-static-let-handle -->
```maxon
public service Box uses T has stopPolicy Drain
	public static let handle = 1
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.generic-body-static-let-handle.maxon:3:20: Duplicate static let 'handle': `Box.handle` is already a type the compiler declares for the service; give the static let a name of its own
```

<!-- test: error.body-static-function-owner -->
```maxon
public service Worker has stopPolicy Drain
	public static function owner() returns bool
		return true
	end 'owner'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.body-static-function-owner.maxon:3:25: Duplicate static function 'owner': `Worker.owner` is already a type the compiler declares for the service; give the static function a name of its own
```

<!-- test: error.body-typealias-handle -->
```maxon
public service Worker has stopPolicy Drain
	public typealias handle = int(0 to 10)
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.body-typealias-handle.maxon:3:19: Duplicate typealias 'handle': `Worker.handle` is already a type the compiler declares for the service; give the typealias a name of its own
```

<!-- test: error.extension-static-let-owner -->
```maxon
public service Worker has stopPolicy Drain
end 'Worker'

extension Worker
	public static let owner = 1
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.extension-static-let-owner.maxon:6:20: Duplicate static let 'owner': `Worker.owner` is already a type the compiler declares for the service; give the static let a name of its own
```

<!-- test: error.extension-static-function-handle -->
```maxon
public service Worker has stopPolicy Drain
end 'Worker'

extension Worker
	public static function handle() returns bool
		return true
	end 'handle'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.extension-static-function-handle.maxon:6:25: Duplicate static function 'handle': `Worker.handle` is already a type the compiler declares for the service; give the static function a name of its own
```

<!-- test: error.extension-typealias-owner -->
```maxon
public service Worker has stopPolicy Drain
end 'Worker'

extension Worker
	public typealias owner = int(0 to 10)
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/service-member-names/error.extension-typealias-owner.maxon:6:19: Duplicate typealias 'owner': `Worker.owner` is already a type the compiler declares for the service; give the typealias a name of its own
```

<!-- test: fields-may-be-named-handle-and-owner -->
```maxon
public service Worker has stopPolicy Drain
	var handle as bool
	var owner as bool

	public function ready() returns bool
		return self.handle and self.owner
	end 'ready'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: instance-methods-may-be-named-handle-and-owner -->
```maxon
public service Worker has stopPolicy Drain
	function handle() returns bool
		return true
	end 'handle'

	function owner() returns bool
		return self.handle()
	end 'owner'

	public function ready() returns bool
		return self.owner()
	end 'ready'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: messages-may-be-named-handle-and-owner -->
```maxon
public service Worker has stopPolicy Drain
	public function handle() returns bool
		return true
	end 'handle'

	public function owner() returns bool
		return false
	end 'owner'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```
