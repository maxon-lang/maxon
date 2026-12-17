---
feature: enum-hashable
status: experimental
keywords: [enum, hashable, equatable, map, hash, equals]
category: type-system
---

# Enum Hashable & Equatable

## Documentation

Enums without associated values automatically conform to `Hashable` and `Equatable`. This allows them to be used as map keys, call `.hash()` and `.equals()`, and satisfy where-clause constraints.

The implementation delegates to the backing type:
- `hash()` returns `self.rawValue.hash()`
- `equals(other)` returns `self.rawValue.equals(other.rawValue)`

For simple enums, the raw value is the ordinal (an `int`). For backed enums (int, float, String, Character), the raw value is the explicit backing value.

Enums with associated values do **not** automatically conform — they have no single raw value to hash.

### Example

```text
enum Color
  red
  green
  blue
end 'Color'

typealias Int = int(i64.min to i64.max)
typealias ColorMap = Map with (Color, Int)
function demo()
	var scores = ColorMap.create()
	try scores.insert(Color.red, value: 100) otherwise ignore
end 'demo'
```

## Tests

<!-- test: simple-enum-as-map-key -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

typealias Int = int(i64.min to i64.max)

typealias ColorMap = Map with (Color, Int)

function main() returns ExitCode
	var m = ColorMap.create()
	try m.insert(Color.red, value: 10) otherwise ignore
	try m.insert(Color.green, value: 20) otherwise ignore
	try m.insert(Color.blue, value: 30) otherwise ignore
	let result = try m.get(Color.green) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: int-backed-enum-as-map-key -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

typealias StatusMap = Map with (HttpStatus, String)

function main() returns ExitCode
	var m = StatusMap.create()
	try m.insert(HttpStatus.ok, value: "OK") otherwise ignore
	try m.insert(HttpStatus.notFound, value: "Not Found") otherwise ignore
	if m.contains(HttpStatus.notFound) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-backed-enum-as-map-key -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
	venus = "Venus"
end 'Planet'

typealias Int = int(i64.min to i64.max)

typealias PlanetMap = Map with (Planet, Int)

function main() returns ExitCode
	var m = PlanetMap.create()
	try m.insert(Planet.earth, value: 1) otherwise ignore
	try m.insert(Planet.mars, value: 2) otherwise ignore
	try m.insert(Planet.venus, value: 3) otherwise ignore
	let result = try m.get(Planet.mars) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: enum-hash-direct -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let d = Direction.south
	let h = d.hash()
	return try h as ExitCode otherwise panic("h is not an exit code")
end 'main'
```
```exitcode
1
```

<!-- test: enum-equals-direct -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let a = Color.green
	let b = Color.green
	let c = Color.red
	if a.equals(b) 'eq'
		if a.equals(c) 'neq'
			return 0
		end 'neq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: error.associated-value-enum-not-hashable -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

typealias ContainerMap = Map with (Container, Integer)

function main() returns ExitCode
	var m = ContainerMap.create()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/enum-hashable/error.associated-value-enum-not-hashable.maxon:10:11: 'Container' must be Equatable for 'Key': declare 'union Container implements stdlib.core.Equatable' and add the method(s) equals
error E3017: specs/enum-hashable/error.associated-value-enum-not-hashable.maxon:10:11: 'Container' must be Hashable for 'Key': declare 'union Container implements stdlib.core.Hashable' and add the method(s) hash
```

<!-- test: char-backed-enum-as-map-key -->
```maxon
enum Grade
	excellent = 'A'
	good = 'B'
	average = 'C'
end 'Grade'

typealias Int = int(i64.min to i64.max)

typealias GradeMap = Map with (Grade, Int)

function main() returns ExitCode
	var m = GradeMap.create()
	try m.insert(Grade.excellent, value: 100) otherwise ignore
	try m.insert(Grade.good, value: 85) otherwise ignore
	let result = try m.get(Grade.excellent) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: enum-map-remove -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

typealias Int = int(i64.min to i64.max)

typealias ColorMap = Map with (Color, Int)

function main() returns ExitCode
	var m = ColorMap.create()
	try m.insert(Color.red, value: 10) otherwise ignore
	try m.insert(Color.green, value: 20) otherwise ignore
	_ = m.remove(Color.red)
	if m.contains(Color.red) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: global-enum-map -->
```maxon
enum LogLevel
	NONE
	ERROR
	INFO
end 'LogLevel'

enum LogCategory
	compiler
	lexer
	parser
end 'LogCategory'

typealias CategoryLevelMap = Map with (LogCategory, LogLevel)

function setCategoryLevel(mutates categoryLevels CategoryLevelMap, category LogCategory, level LogLevel)
	try categoryLevels.insert(category, value: level) otherwise ignore
end 'setCategoryLevel'

function getCategoryLevel(categoryLevels CategoryLevelMap, category LogCategory) returns LogLevel
	return try categoryLevels.get(category) otherwise LogLevel.NONE
end 'getCategoryLevel'

function main() returns ExitCode
	var categoryLevels = CategoryLevelMap.create()
	setCategoryLevel(categoryLevels, category: LogCategory.compiler, level: LogLevel.INFO)
	setCategoryLevel(categoryLevels, category: LogCategory.lexer, level: LogLevel.ERROR)
	let compilerLevel = getCategoryLevel(categoryLevels, category: LogCategory.compiler)
	let lexerLevel = getCategoryLevel(categoryLevels, category: LogCategory.lexer)
	let r1 = match compilerLevel 'c'
		INFO gives true
		NONE gives false
		ERROR gives false
	end 'c'
	let r2 = match lexerLevel 'l'
		ERROR gives true
		NONE gives false
		INFO gives false
	end 'l'
	if r1 and r2 'both'
		return 1
	end 'both'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: enum-map-for-in-insert -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	var m = [Color.red: 10 as Count, Color.green: 20 as Count, Color.blue: 30 as Count]
	let redVal = try m.get(Color.red) otherwise 0
	m.upsert(Color.red, value: try redVal + 1 otherwise panic("out of range"))
	let result = try m.get(Color.red) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```
