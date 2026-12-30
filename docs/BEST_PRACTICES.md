# Maxon Best Practices

A practical guide to writing robust, idiomatic, and maintainable Maxon code. This complements the [Style Guide](STYLE_GUIDE.md) (which covers formatting) by focusing on design patterns, safety, and effective use of language features.

---

## Table of Contents

1. [Type Safety](#type-safety)
2. [Error Handling](#error-handling)
3. [Variables and Mutability](#variables-and-mutability)
4. [Memory and Ownership](#memory-and-ownership)
5. [Views](#views)
6. [Destructors](#destructors)
7. [Functions](#functions)
8. [Pattern Matching](#pattern-matching)
9. [Collections](#collections)
10. [Types and Interfaces](#types-and-interfaces)
11. [Services and Concurrency](#services-and-concurrency)
12. [Program Structure](#program-structure)

---

## Type Safety

### Use Meaningful Ranged Type Aliases

Every numeric type must go through a `typealias` with range constraints. Use this as a design tool, not just a requirement to satisfy the compiler. Choose ranges that reflect the actual domain of your values.

```maxon
// Good: ranges communicate intent and catch bugs at compile time
typealias Port = int(0 to 65535)

typealias Percentage = float(0.0 to 100.0)

typealias Pixel = int(0 to 255)

// Wide ranges are fine when no concrete upper bound exists
typealias LineNumber = int(0 to u64.max) // no inherent max
```

When a value genuinely has no meaningful range constraint (like a general-purpose counter), declare a typealias whose name describes the *purpose* and use a wide range:

```maxon
typealias VisitCount = int(0 to u64.max) // non-negative

typealias FrameDelta = int(i64.min to i64.max) // signed
```

Give your own aliases names that carry domain information; a generic name like `Index` tells a reader nothing the field name does not already say. For the size of a collection, use the standard library's `Count`, which is what `count()` returns.

When one of your aliases shares a name with a standard-library alias, use the library's where it fits, and otherwise rename yours. Both declarations are legal — yours is what the bare name means and the library's is `stdlib.Name` — but they are two types, and every value crossing between them needs a cast.

### Create Type Aliases for Collections Early

Define collection type aliases alongside the element type. This keeps type declarations together and avoids repeating `Array with MyType` throughout the code.

```maxon
typealias TaskPriority = int(0 to 10)

type Task
	export var name as String
	export var priority as TaskPriority
end 'Task'

typealias TaskArray = Array with Task

typealias TaskList = List with Task
```

### Use Explicit Conversions

A number converts to another type only through a named ranged typealias, and a conversion that may not fit is an operation that can fail: it is covered by a `try` (E3057 otherwise). A float becomes an integer only through a function that says how.

```maxon
typealias Pixel = int(0 to 255)

function toPixel(value Count) returns Pixel
	return try value as Pixel otherwise 255 // a narrowing conversion states what happens when it does not fit
end 'toPixel'

function main() returns ExitCode
	let rounded = round(3.7) // 4.0
	let truncated = trunc(3.7) // 3
	print("{rounded} {truncated} {toPixel(300)}\n")
	return 0
end 'main'
```

The compiler rejects bare primitive cast targets: cast through a named ranged typealias instead.

---

## Error Handling

Maxon's error-handling vocabulary is expressive: single-statement `otherwise` (value, panic, return, throw, break, continue, ignore), multi-line handler blocks with optional error binding, and union error types that can carry associated values. Integer arithmetic, conversions and collection access that can fail are covered by the same `try` (E3057 where nothing covers them; E3944 where a `try` covers nothing that can fail). The conventions below describe when to reach for each form.

### Prefer Single-Statement `otherwise`

Use a block handler only when the recovery genuinely needs multiple statements, needs the error value, or needs to inspect its variants. A handler whose body is a single `return`, `continue`, `break`, `throw`, `panic`, or literal default should be a single-statement `otherwise`.

<!-- within:
typealias Seconds = int(0 to 3600)

typealias Settings = Map with (String, Seconds)

typealias Stack = Array with Count

type Project
	export var types as Settings
end 'Project'

union FileError implements Error
	notFound(path FilePath)
	permissionDenied(path FilePath)
end 'FileError'

union ConfigError implements Error
	readError(path FilePath)
end 'ConfigError'

function readFile(path FilePath) returns String throws FileError
	if not File.exists(path) then throw FileError.notFound(path.clone())
	return "contents"
end 'readFile'

function load(config Settings, bytes ByteArray, i ElementIndex, mutates stack Stack, mutates project Project, t Seconds) returns Count throws ConfigError
	while true 'each'
		let path = FilePath from "settings.toml"
		let name = "entry"
		...
	end 'each'
	return 0
end 'load'
-->
```maxon fragment
// Good: single-statement forms
let value = try config.get("timeout") otherwise 30
let ch = try bytes.get(i) otherwise panic("bounds proven above")
try stack.pop() otherwise break
try project.types.insert(name, value: t) otherwise continue
let content = try readFile(path) otherwise throw ConfigError.readError(path)

// Bad: wrapping a single statement in a block
try readFile(path) otherwise 'fail'
	return 1
end 'fail'

// Good: block form earns its weight when it branches on the error
try readFile(path) otherwise (e) 'fail'
	match e 'report'
		notFound(p) then printError("missing: {p.path}")
		permissionDenied(p) then printError("denied: {p.path}")
	end 'report'
	return 1
end 'fail'
```

### Give `otherwise` a Default Only Where It Is a Real Value

A literal after `otherwise` is right where it is a value of the data, which the code then uses as it would any other: a timeout that the settings do not name. It is wrong where it stands for "there was none" and later code compares with it to find that out: two situations then share one value, and a caller that leaves out the comparison computes with it. Say what a miss means where it happens, with `otherwise break`, `otherwise return`, `otherwise throw` or a block, or bind the value with `if let`.

<!-- within:
typealias BindingPower = int(0 to 100)

typealias Seconds = int(0 to 3600)

typealias Settings = Map with (String, Seconds)

enum TokenKind
	plus
	word
end 'TokenKind'

type Token
	export var kind as TokenKind
end 'Token'

typealias Tokens = Array with Token

enum OperatorError implements Error
	notAnOperator
end 'OperatorError'

function infixBindingPower(kind TokenKind) returns BindingPower throws OperatorError
	if kind == TokenKind.word then throw OperatorError.notAnOperator
	return 10
end 'infixBindingPower'

function parse(config Settings, tokens Tokens)
	for opToken in tokens 'operators'
		...
	end 'operators'
end 'parse'
-->
```maxon fragment
// Good: a timeout that the settings do not name is 30 seconds.
let timeout = try config.get("timeout") otherwise 30

// Good: a token that is no operator ends the loop here.
let power = try infixBindingPower(opToken.kind) otherwise break 'operators'

// Avoid: 0 stands for "no operator", which the code below has to compare for.
let unclear = try infixBindingPower(opToken.kind) otherwise 0
print("{timeout} {power} {unclear}\n")
```

### Promote Invariant-Hiders to Panic

Where the compiler can prove the access safe from a bounds check, loop guard or just-executed push, write no `try` at all: a `try` there is E3944. Where you know the `otherwise` path is unreachable but the checker cannot prove it (the guard lives in another function, or in data it cannot follow), use `otherwise panic("...")` — not a literal default. A silent default turns a latent bug into data corruption; a panic surfaces it immediately, with its source location. The panic message should name the invariant that must have broken.

<!-- within:
typealias ValueId = int(0 to 1000)

typealias ValueTable = Array with ValueId

function incrementUse(bytes ByteArray, len Count, i ElementIndex, table ValueTable, valueId ElementIndex) returns ValueId
	...
	return current
end 'incrementUse'
-->
```maxon fragment
// A bounds check the checker cannot follow — panic makes the invariant explicit.
while i < len 'scan'
	let b = try bytes.get(i) otherwise panic("scan: i < len just succeeded but get({i}) failed")
	// ...
end 'scan'

// An index the checker cannot relate to the array.
let current = try table.get(valueId) otherwise panic("incrementUse: valueId was checked by the caller but get failed")
```

### Use `otherwise ignore` for Best-Effort Operations

Only ignore errors when failure genuinely doesn't matter — cleanup after the real work is done, idempotent registrations, best-effort logging.

<!-- within:
typealias Registry = Map with (String, Count)

enum SaveError implements Error
	failed
end 'SaveError'

function deleteTempFile(path FilePath) throws SaveError
	if not File.exists(path) then throw SaveError.failed
end 'deleteTempFile'

function saveUserData(data String) throws SaveError
	if data.isEmpty() then throw SaveError.failed
end 'saveUserData'

function finish(path FilePath, mutates registry Registry, consumes name String, info Count, data String)
	...
end 'finish'
-->
```maxon fragment
// Acceptable: cleanup that may fail harmlessly
try deleteTempFile(path) otherwise ignore
try registry.insert(name, value: info) otherwise ignore // idempotent

// Bad: silently swallowing a real failure
try saveUserData(data) otherwise ignore
```

### Propagate Errors With Bare `try`

When a throwing function cannot meaningfully recover from an inner error, propagate with bare `try` (no `otherwise`).

<!-- within:
type Config
	export var source as String

	export static function create(consumes source String) returns Config
		return Config{source: source}
	end 'create'
end 'Config'

enum ConfigError implements Error
	unreadable
	empty
end 'ConfigError'

function readFile(path FilePath) returns String throws ConfigError
	if not File.exists(path) then throw ConfigError.unreadable
	return "contents"
end 'readFile'

function parseContents(contents String) returns Config throws ConfigError
	if contents.isEmpty() then throw ConfigError.empty
	return Config.create(contents.clone())
end 'parseContents'

...
-->
```maxon fragment
function loadConfig(path FilePath) returns Config throws ConfigError
	let contents = try readFile(path) // propagates
	return try parseContents(contents) // propagates
end 'loadConfig'
```

### `panic` for Invariants, `throw` for Expected Failures

`panic` terminates the program with its message and source location. Use it for invariant violations — cases that cannot legitimately occur and which a caller cannot reasonably handle. Use `throw` for failures the caller might want to recover from.

<!-- within:
typealias ValueId = int(0 to 1000)

typealias ValueIdArray = Array with ValueId

type User
	export var name as String
end 'User'

typealias Users = Map with (String, User)

union LookupError implements Error
	notFound(name String)
end 'LookupError'

type Registry
	var users as Users
	...
end 'Registry'
-->
```maxon fragment
// panic: invariant; this is a bug if it fires.
function definitionOf(defs ValueIdArray, slot ElementIndex) returns ValueId
	return try defs.get(slot) otherwise panic("definitionOf: the renamer gives every slot it hands out a definition")
end 'definitionOf'

// throw: the caller can decide what to do.
function findUser(name String) returns User throws LookupError
	let info = try users.get(name) otherwise throw LookupError.notFound(name.clone())
	return info.clone()
end 'findUser'
```

### Error Types: Use a Union With Associated Values When Throw Sites Have Useful Context

Define error types as unions that carry the context callers need. If every throw site has a path, token, or position in scope, the error type should carry it. Reserve bare enums for error types whose variants genuinely have no useful payload.

```maxon
// Good: throw sites have paths in scope, so the error carries them.
union CompileError implements Error
	fileNotFound(path FilePath)
	directoryNotFound(path FilePath)
	readError(path FilePath)
	compileError
end 'CompileError'

// Good: argument parsing failure carries the offending argument.
union ArgError implements Error
	invalidOption(arg String)
end 'ArgError'

// OK: signal-only error type with no useful payload.
enum BlockRefLookupError implements Error
	notInFunction
end 'BlockRefLookupError'
```

### Avoid Sentinel-Return APIs

A function that returns `-1`, `""`, or another magic value for "not found" or "failed" makes every caller compare before it uses the result, and nothing tells a caller that forgot. A function that can find nothing, or fail, throws a named error, which the caller takes with `try ... otherwise`. `""` or `-1` is right only where it is a value of the data, such as the text of an empty report or the `-1` of a comparison of two values.

<!-- within:
typealias VarSlot = int(-1 to 1000)

type VarInfo
	export var slot as VarSlot
end 'VarInfo'

typealias VarMap = Map with (String, VarInfo)

union VarRegistryLookupError implements Error
	notFound(name String)
end 'VarRegistryLookupError'

function useSlot(slot VarSlot)
	print("{slot}\n")
end 'useSlot'

...
-->
```maxon fragment
// Good: caller uses if-let and branches structurally.
function lookup(vars VarMap, name String) returns VarSlot throws VarRegistryLookupError
	let info = try vars.get(name) otherwise throw VarRegistryLookupError.notFound(name.clone())
	return info.slot
end 'lookup'

// Caller:
function useVariable(vars VarMap, name String)
	if let slot = try lookup(vars, name: name) 'found'
		useSlot(slot)
	end 'found'
end 'useVariable'
```

<!-- within:
typealias VarSlot = int(-1 to 1000)

type VarInfo
	export var slot as VarSlot
end 'VarInfo'

typealias VarMap = Map with (String, VarInfo)

...
-->
```maxon fragment
// Avoid: sentinel return forces every caller to branch on >= 0 or similar.
function lookup(vars VarMap, name String) returns VarSlot
	let info = try vars.get(name) otherwise return -1 // sentinel
	return info.slot
end 'lookup'
```

A value that may be absent where it is stored (a field, an element, a parameter) is a union declared beside its owner, whose cases name its states.

```maxon
typealias Seconds = int(0 to 3600)

union TimeLimit
	unlimited
	seconds(count Seconds)
end 'TimeLimit'
```

### Exhaustive `match` Over Enums and Unions

A `match` on a closed set of variants should cover every case explicitly. When you want a catch-all, use `default panic("...")` for unreachable cases or `default throws ...` to turn unmatched variants into an error — never `default` with a placeholder value that silently propagates.

<!-- within:
enum Status
	ok
	notFound
	serverError
end 'Status'

enum TokenKind
	intLiteral
	stringLiteral
	newline
end 'TokenKind'

function handleInt()
	print("int\n")
end 'handleInt'

function handleString()
	print("string\n")
end 'handleString'

function demo(status Status, tokenKind TokenKind)
	...
end 'demo'
-->
```maxon fragment
// Good: explicit, exhaustive.
let code = match status 'check'
	ok gives 0
	notFound gives 1
	serverError gives 2
end 'check'

// Good: catch-all that crashes with context if a new variant is added.
match tokenKind 'classify'
	intLiteral then handleInt()
	stringLiteral then handleString()
	default panic("classify: unhandled token kind {tokenKind}")
end 'classify'
```

---

## Variables and Mutability

### Default to `let` for Names That Never Change

Use `let` unless you need to reassign or write through the name. A `let` is a read-only place: it is not reassigned, and a field store, a `mutates` method or a `mutates` argument through it is E2013. This communicates intent and prevents accidental changes.

```maxon
typealias Score = int(0 to 100)

typealias Scores = Array with Score

function computeScore(item Score) returns Score
	return item
end 'computeScore'

function main() returns ExitCode
	let maxRetries = 3 // constant, never changes
	let userName = "ada" // assigned once
	var buffer = ByteArray.create(0) // a let is read-only: push writes the array, so it needs a var
	buffer.push(1)
	var retryCount = 0 as Count // needs to be incremented
	retryCount = 1
	let items = Scores from [10, 80]
	var results = Scores.create(0)
	for item in items 'process' // variable declared where it is needed
		let score = computeScore(item)
		if score > 50 'above'
			results.push(item)
		end 'above'
	end 'process'
	print("{maxRetries} {userName} {retryCount} {results.count()}\n")
	return 0
end 'main'
```

### Keep Variable Scope Narrow

Declare variables as close to their first use as possible. This improves readability. The example above declares `score` inside the loop that uses it; declaring everything at the top of the function (`var score = 0 as Score`, `let temp = ""`, ...) and assigning 30 lines later hides what each name is for.

### Use `_` to Discard Intentionally

When you do not need a value (loop variable, tuple element, a result), use `_` to signal this clearly. In match arms, omit the parentheses entirely when you don't care about the associated value.

```maxon
typealias Names = Array with String

union Outcome
	success(value Count)
	failure(code Count)
end 'Outcome'

function incrementCounter() returns Count
	return 1
end 'incrementCounter'

function isSuccess(result Outcome) returns bool
	// In matches, omit the binding entirely if you don't need the associated value
	match result 'check'
		success then return true
		failure then return false
	end 'check'
end 'isSuccess'

function main() returns ExitCode
	let entries = Names from ["ada", "bo"]
	// Iterate directly when only the element matters (use enumerated() when you need the index)
	for name in entries 'loop'
		print("{name}\n")
	end 'loop'
	// Discard a result you do not need
	_ = incrementCounter()
	// Discard a tuple element
	let (first, _) = (1, 2)
	print("{first} {isSuccess(Outcome.success(1))}\n")
	return 0
end 'main'
```

---

## Memory and Ownership

### Understand Ownership: One Owner, Moves and Borrows

A record, union, `String` or collection has one owner. Binding it to another name, storing it or returning it **moves** it, and the old name is unusable (E3102); every other access is a borrow that cannot outlive the call that made it. Two names never reach one record, so a write through one is never seen through another.

### Clone Explicitly When You Need Independence

If you need to change a value without affecting the original, clone it. Maxon makes copies explicit so there are no hidden allocations. Reading an element of a collection lends it; keeping one is a `.clone()`.

```maxon
typealias Coord = int(0 to 1000)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

typealias Points = Array with Point

function sortedCopy(items Points) returns Points
	var copy = items.clone() // an independent copy; the caller's array is untouched
	copy.sortBy(function(a, b) gives a.x.compare(b.x))
	return copy
end 'sortedCopy'

type Settings
	export var retries as Count
	export var name as String

	static function create(consumes name String) returns Settings
		return Settings{retries: 3, name: name}
	end 'create'
end 'Settings'

function loadDefaults() returns Settings
	return Settings.create("defaults")
end 'loadDefaults'

function main() returns ExitCode
	var a = Point.create(1, y: 2)
	var b = a.clone() // an independent deep copy
	b.x = 50 // a.x is unchanged
	let moved = a // a is a var: its record moves into moved, and reading a afterwards is E3102
	let defaults = freeze(loadDefaults())
	var edited = thaw(defaults) // only the edited copy is a copy
	edited.retries = 5
	let points = Points from [b.clone(), moved.clone()]
	let sorted = sortedCopy(points)
	print("{b.x} {moved.x} {edited.retries} {defaults.retries} {sorted.count()}\n")
	return 0
end 'main'
```

### Share Frozen Data, and Thaw Only to Write

Frozen data (`freeze(x)`) is written by nobody, so any number of holders can share it without a copy (`share(f)`). Freeze data that is built once and read by many holders, and `thaw` only where a mutable copy is needed. A write through frozen data is E3197. The example above freezes the defaults and edits a thawed copy.

### Choose the Parameter Convention That Says What the Function Does

A parameter is a read-only borrow by default; write `mutates` where the function changes the caller's value and `consumes` where it takes ownership (stores it, returns it). The marker is the function's contract and the checker holds callers and bodies to it.

```maxon
type Token
	export var text as String

	static function create(consumes text String) returns Token // takes ownership: stored in the field
		return Token{text: text}
	end 'create'
end 'Token'

function describe(token Token) returns Count // reads only
	return token.text.count()
end 'describe'

function rename(mutates token Token) // writes the caller's token
	token.text = "renamed"
end 'rename'

function main() returns ExitCode
	var token = Token.create("name")
	rename(token)
	print("{describe(token)}\n")
	return 0
end 'main'
```

### Bind a `let` Wherever the Name Never Changes

A `let` of a borrowed result (`let first = try items.first() otherwise return`, `let t = text.trim()`) binds the place with no copy and owns nothing; it holds what it borrows from until its last use, so changing the collection while it is still read is E3186. Write `var` only for a name that is reassigned or written through.

---

## Views

### Read Through a View, and Copy What You Keep

A String's `trim`, `slice` and `sliceBytes` and an array's `slice` give a view: the same storage, with no copy. Pass a view to a function that only reads. Where the value must outlive what it was made from, or what it was made from must change first, copy it: `.clone()` for a String view, `toArray()` for an array view. See [Values That Hold a Borrow](LANGUAGE_REFERENCE.md#values-that-hold-a-borrow).

```maxon
typealias Lines = Array with String

function record(mutates log Lines, line String)
	let message = line.trim() // a view: nothing is copied to test it
	if not message.isEmpty() then log.push(message.clone()) // the log keeps a String of its own
end 'record'

function main() returns ExitCode
	var log = Lines.create(0)
	record(log, line: "  started  ")
	record(log, line: "   ")
	for line in log 'each'
		print("[{line}]\n")
	end 'each'
	return 0
end 'main'
```

```stdout
[started]
```

---

## Destructors

### Give a Type a Destructor When a Value Must Not Be Forgotten

A method whose receiver is `destructs self` is a destructor. A value of a type that declares one cannot be dropped: every path out of its scope calls a destructor or moves the value on (E3919). Use it where something has to happen, such as a commit or a close, and name each destructor for the outcome. What a service's state holds is ended by the service's `finish`, through `Ends`. See [Destructors](LANGUAGE_REFERENCE.md#destructors).

```maxon
type Draft
	var title as String

	static function start(consumes title String) returns Self
		return Self{title: title}
	end 'start'

	function publish(destructs self)
		print("publish {title}\n")
	end 'publish'

	function discard(destructs self)
		print("discard {title}\n")
	end 'discard'
end 'Draft'

function settle(consumes draft Draft, approved bool)
	if approved 'approved'
		draft.publish()
	end 'approved' else 'rejected'
		draft.discard()
	end 'rejected'
end 'settle'

function main() returns ExitCode
	settle(Draft.start("notes"), approved: true)
	settle(Draft.start("scratch"), approved: false)
	return 0
end 'main'
```

```stdout
publish notes
discard scratch
```

---

## Functions

### Use the First-Positional, Rest-Named Convention

The first argument is positional. Subsequent arguments use `name: value` syntax (E2053 otherwise). This reads naturally at call sites. When the first parameter has a default, a call may skip it and name a later one first: `connect(port: 8080)` against `function connect(host String = "localhost", port Port = 80)`. Naming the first argument when its parameter has no default is E2052.

### Use Default Parameters for Optional Configuration

Default parameters make the common case simple. Closures work well for sort comparators, map transforms, and filter predicates; keep them short, and leave out the parameter types where the callee declares its callback with a function type.

```maxon
typealias Port = int(0 to 65535)

typealias Milliseconds = int(0 to 3600000)

typealias Priority = int(0 to 10)

typealias Priorities = Array with Item

type Item
	export var priority as Priority
	export var isActive as bool

	static function create(priority Priority, isActive bool) returns Item
		return Item{priority: priority, isActive: isActive}
	end 'create'
end 'Item'

function connect(host String, port Port = 8080, timeout Milliseconds = 5000)
	print("{host} {port} {timeout}\n")
end 'connect'

function createUser(name String, role String, active bool)
	print("{name} {role} {active}\n")
end 'createUser'

function main() returns ExitCode
	var items = Priorities from [Item.create(2, isActive: true), Item.create(1, isActive: false)]
	var array = Priorities.create(0)
	print("hello\n")
	connect("localhost", port: 8080)
	createUser("alice", role: "admin", active: true)
	connect("localhost") // uses defaults
	connect("example.com", port: 443, timeout: 10000) // override both
	items.sortBy(function(a, b) gives a.priority.compare(b.priority))
	let active = items.filter(function(u) gives u.isActive)
	print("{active.count()}\n")
	return 0
end 'main'
```

### Return What a Function Makes

A function returns what it makes: one value, or a tuple of several, which the caller destructures. A function that can miss throws, with an error without a payload where a miss has nothing to say, and a question of whether something is there is a `bool` predicate (`contains`, `has…`). A `mutates` parameter is for a value that the caller already has.

A tuple of up to four integers, `bool`s or enums costs no allocation and comes back in registers. One with a managed element, such as a `String` or a record, costs a box where the call is not inlined.

```maxon
typealias Score = int(0 to 1000)

typealias Place = int(0 to 1000)

typealias Scores = Array with Score

enum SearchError implements Error
	notFound
end 'SearchError'

function firstOver(scores Scores, limit Score) returns (Place, Score) throws SearchError
	var place = 0 as Place
	for score in scores 'each'
		if score > limit then return (place, score)
		place = try place + 1 otherwise panic("too many scores")
	end 'each'
	throw SearchError.notFound
end 'firstOver'

function main() returns ExitCode
	let scores = Scores from [10, 80, 40]
	let (place, score) = try firstOver(scores, limit: 50) otherwise return 1
	print("{score} at {place}\n")
	return 0
end 'main'
```

```stdout
80 at 1
```

### Handle Pure vs Impure Return Values Correctly

Discard a result you do not need explicitly with `_ = f()`. The lint rules that a pure function's result must be used (`E3064`) and an impure one's discarded on purpose (`E3065`) are `maxon lint`'s, which `build` and `check` leave out; lint the code before handing it back.

### Append a String's Bytes with `appendString`

`bytes.appendString(text)` adds the UTF-8 bytes of a String to a `ByteArray`, and writes an interpolated literal into it part by part. The lint rule `E3923` refuses `bytes.append(text.toByteArray())`, which says the same by way of an array made for the call, and `maxon lint --fix` rewrites it.

---

## Pattern Matching

### Prefer `match` Over Chained `if` for Enums and Unions

`match` guarantees exhaustiveness. If a new case is added to an enum or union, the compiler forces you to handle it (E2026). Unions have no `==`/`!=` (E3066): only `match` reads a payload, and the case itself is also readable as `.name`, `.ordinal` or `.rawValue`. An arm names its case bare (`north`), never `Direction.north` (E3075). A block label may not repeat the name of the function that holds it (E2081).

### Use `default throws` or `default panic` for Partial Matching

When you intentionally handle only a subset of enum or union cases, use `default throws` (for recoverable situations) or `default panic` (for bugs). Use `gives` instead of `then` to make the match an expression, and range patterns for numeric classification.

```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function navigate(direction Direction)
	match direction 'turn'
		north then print("up\n")
		south then print("down\n")
		east then print("right\n")
		west then print("left\n")
	end 'turn'
end 'navigate'

enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

union Shape
	circle(r Count)
	square(s Count)
	triangle(t Count)
end 'Shape'

enum ShapeError implements Error
	unsupported
end 'ShapeError'

function areaOf(shape Shape) returns Count throws ShapeError
	return match shape 'calc'
		circle(r) gives try 3 * r * r otherwise 0
		square(s) gives try s * s otherwise 0
		default throws ShapeError.unsupported
	end 'calc'
end 'areaOf'

enum Token
	plus
	minus
	times
end 'Token'

function lex(token Token)
	match token 'emit'
		plus then print("add\n")
		minus then print("sub\n")
		default panic("unexpected token in expression")
	end 'emit'
end 'lex'

function label(status HttpStatus) returns String
	return match status 'text'
		ok gives "Success"
		notFound gives "Not Found"
		serverError gives "Server Error"
	end 'text'
end 'label'

function classify(codepoint Count) returns String
	return match codepoint 'bucket'
		0 to 127 gives "ASCII"
		128 to 2047 gives "2-byte UTF-8"
		2048 to 65535 gives "3-byte UTF-8"
		default gives "4-byte UTF-8"
	end 'bucket'
end 'classify'

function main() returns ExitCode
	navigate(Direction.north)
	lex(Token.plus)
	print("{label(HttpStatus.notFound)} {classify(300)} {try areaOf(Shape.square(3)) otherwise 0}\n")
	return 0
end 'main'
```

### Name the Skipped Cases with an `or`-Chain and `break`

When matching an enum or union where you only care about a few cases, you cannot use `default` (it must be `default throws` or `default panic`). Instead, name the remaining cases in an `or`-chain — one alternative per line — with `break` to skip them silently.

```maxon
typealias Register = int(0 to 15)

typealias Address = int(0 to 65535)

union Instruction
	add(dst Register, src Register)
	sub(dst Register, src Register)
	load(dst Register, addr Address)
	store(src Register, addr Address)
	nop
	halt
end 'Instruction'

function optimizeAdd(dst Register, src Register)
	print("add {dst} {src}\n")
end 'optimizeAdd'

function optimize(instruction Instruction)
	// Only optimize add instructions, skip everything else
	match instruction 'pick'
		add(dst, src) then optimizeAdd(dst, src: src)
		sub or
		load or
		store or
		nop or
		halt then break
	end 'pick'
end 'optimize'

enum Severity
	trace
	debug
	info
	warning
	error
	fatal
end 'Severity'

function handle(severity Severity)
	// Only act on serious levels
	match severity 'filter'
		error then print("error\n")
		fatal then print("fatal\n")
		trace or
		debug or
		info or
		warning then break
	end 'filter'
end 'handle'

union Outcome
	success(user String)
	failure(errorCode Count, message String)
	pending
end 'Outcome'

function retry()
	print("retry\n")
end 'retry'

function report(result Outcome)
	match result 'handle'
		success(user) then print("{user}\n")
		failure(errorCode, message) then print("{errorCode}: {message}\n")
		pending then retry()
	end 'handle'
end 'report'

function main() returns ExitCode
	optimize(Instruction.add(1, src: 2))
	handle(Severity.fatal)
	report(Outcome.failure(404, message: "missing"))
	return 0
end 'main'
```

This is preferable to `default throws` or `default panic` because the unhandled cases are not errors — they are simply not relevant.

**Naming them is the point.** Add a case to `Instruction` and the match stops compiling (E2026), naming the case you have not decided about. A `default` would swallow it, and so would a range: a range covers the cases whose declaration position falls in its span, so a case inserted inside that span would be absorbed silently. That is why a range over cases is not in the grammar and the cases are spelled instead. Use descriptive names for match bindings (`success(user)`, `failure(errorCode, message)`) so the code reads clearly.

---

## Collections

### Create Arrays at Their Known Size

When you know how many elements you will add, create the array with that capacity to avoid repeated reallocations. `create(n, zeroed: false)` makes an empty array with room for `n` elements, in one allocation when they take at most 232 bytes; `reserve` grows an array that already exists.

### Use `try...otherwise` for Collection Access That Can Fail

Array `get`, Map `get`, and List access methods throw when the index or key is not there. Wrap them with `try`, unless the range analysis proves the access safe (a `for i in 0 upto xs.count()` loop, or a `get` right after a `push`): then the `try` is E3944 and the access is a bare call.

### Choose the Right Collection and Iterate Directly

- **Array**: Random access, contiguous memory. Best for most use cases.
- **List**: Efficient append and removal at both ends (a ring buffer). Use when you need a queue or deque.
- **Map**: Key-value lookup. Keys must implement `Hashable`.
- **Set**: Unique elements. Elements must implement `Hashable`.

Use `for...in` loops; use `enumerated()` when you need the index. A read of an element lends it, so `try map.get(key) otherwise fallback` over a record gives a borrow and a copy is written `.clone()`. `for mutates x in xs` changes the elements in place.

```maxon
typealias Score = int(0 to 100)

typealias Scores = Array with Score

typealias UserMap = Map with (String, Score)

typealias CitySet = Set with String

typealias TaskList = List with Score

function transform(item Score) returns Score
	return item
end 'transform'

function lookup(map UserMap, key String, defaultValue Score) returns Score
	return try map.get(key) otherwise defaultValue.clone() // Map get throws when the key is absent
end 'lookup'

function main() returns ExitCode
	// Create arrays at their known size: room for 10 elements in one allocation
	let inputs = Scores from [1, 2, 3]
	var results = Scores.create(inputs.count(), zeroed: false)
	for item in inputs 'process'
		results.push(transform(item))
	end 'process'
	// Array: ordered data with index access
	var scores = Scores.create(0)
	scores.push(3)
	let element = try scores.get(5) otherwise 0 // an index not proven inside the array throws
	// Map: fast lookup by key
	var userCache = UserMap.create()
	userCache.upsert("a", value: 5)
	// Set: track unique items
	var visited = CitySet.create()
	visited.insert("Oslo")
	// List: queue with O(1) append and removeFirst at both ends (a ring buffer)
	var taskQueue = TaskList.create()
	taskQueue.append(1)
	let first = try taskQueue.first() otherwise 0
	// With the index of each element
	for (i, name) in scores.enumerated() 'list'
		print("{i}: {name}\n")
	end 'list'
	print("{lookup(userCache, key: "a", defaultValue: 0)} {element} {first} {results.count()}\n")
	return 0
end 'main'
```

---

## Types and Interfaces

### Use `export` Selectively

Export only the public API. Keep internal helpers, fields, and utility methods private. This reduces coupling and makes refactoring safer. A declaration may not expose a type less visible than itself (E3167).

```maxon
export typealias BytePos = int(0 to u64.max)

export type Ast
	export var size as Count

	static function create() returns Ast
		return Ast{size: 0}
	end 'create'
end 'Ast'

export type Parser
	var source as String // private field
	export var position as BytePos // public field

	static function create(consumes source String) returns Parser
		return Parser{source: source, position: 0}
	end 'create'

	export function parse() returns Ast // public API
		return Ast.create()
	end 'parse'

	function skipWhitespace() // internal helper, not exported
		print("{source.count()}\n")
	end 'skipWhitespace'
end 'Parser'
```

### Use Static Methods for Construction

Static methods provide named constructors that are clearer than struct literals for complex initialization. A struct literal outside the type's own methods is E3076, so a factory is the one way in.

```maxon
typealias Port = int(0 to 65535)

typealias Milliseconds = int(0 to 3600000)

type Connection
	var host as String
	var port as Port
	var timeout as Milliseconds

	static function createDefault(consumes host String) returns Connection
		return Connection{host: host, port: 8080, timeout: 5000}
	end 'createDefault'

	static function createSecure(consumes host String) returns Connection
		return Connection{host: host, port: 443, timeout: 10000}
	end 'createSecure'

	function describe() returns String
		return "{host}:{port}"
	end 'describe'
end 'Connection'

function main() returns ExitCode
	// Clear at the call site
	let conn = Connection.createSecure("example.com")
	print("{conn.describe()}\n")
	return 0
end 'main'
```

### Use Static Fields for Shared Precomputed Values

A `static let` is image data laid down before `main`, and every read shares the one read-only copy. Use it for lookup tables and precomputed constants, which no call rebuilds. Its initializer calls nothing but a literal factory (E3220, [Constant Data](LANGUAGE_REFERENCE.md#constant-data)): build a value that needs another call in a function where it is used. `.clone()` gives a mutable copy.

```maxon
type Classifier
	static let whitespace = CharacterSet.whitespacesAndNewlines
	static let digits = CharacterSet.decimalDigits

	export static function isWhitespace(c Character) returns bool
		return Classifier.whitespace.contains(c)
	end 'isWhitespace'

	export static function isDigit(c Character) returns bool
		return Classifier.digits.contains(c)
	end 'isDigit'
end 'Classifier'
```

### Implement Standard Interfaces

Implement `Hashable`, `Equatable`, `Stringable`, and `Comparable` where appropriate. This enables your types to work with collections, comparisons, string interpolation, and sorting. Every `Copyable` type has `clone()` already, so a type does not declare one.

```maxon
typealias Degrees = float(f64.min to f64.max)

type Coordinate implements Hashable, Equatable, Stringable
	export var lat as Degrees
	export var lon as Degrees

	static function create(lat Degrees, lon Degrees) returns Coordinate
		return Coordinate{lat: lat, lon: lon}
	end 'create'

	function hash() returns HashValue
		var hasher = Hasher.create()
		hasher.combine(lat.hash() as HashDigest)
		hasher.combine(lon.hash() as HashDigest)
		return hasher.finalize()
	end 'hash'

	function equals(other Coordinate) returns bool
		return lat == other.lat and lon == other.lon
	end 'equals'

	function toString() returns String
		return "({lat:.4}, {lon:.4})"
	end 'toString'
end 'Coordinate'

function main() returns ExitCode
	let c = Coordinate.create(59.9, lon: 10.7)
	print("{c} {c.hash() == c.clone().hash()}\n")
	return 0
end 'main'
```

### Use `where` Clauses to Constrain Generic Types

Constrain type parameters to document requirements and catch misuse at compile time. Code over a type parameter is checked once, so it may copy or drop a value of that type only under a bound (`Copyable`, `Droppable`).

```maxon
type SortedList uses T where T implements Comparable and Equatable
	var items as Array with T

	function insert(mutates self, consumes item T) // T is guaranteed to support comparison
		self.items.push(item)
	end 'insert'
end 'SortedList'
```

---

## Services and Concurrency

### Choose a `parallel` Loop or a Service by What Is Shared

- **`parallel`** runs independent iterations on the processors. Each changes only its own element and what it declares, so results go into a preallocated array and are combined after the loop.
- **A service** owns state that changes and that several parts of a program use. It handles one message at a time. Data that is only read needs none: `freeze` it.
- **`async`** overlaps waiting within one green thread. It does not use another processor.

See [Concurrency](LANGUAGE_REFERENCE.md#concurrency).

### Say How a Service Ends, and Stop Every Owner

`spawn` gives an owner, which every path stops or moves on (E3919). `o.stop()` in a task returns once the service has ended, so what `main` stops has ended before the process does. Declare `has stopPolicy Drain` for work that must happen, which a stop runs to the end, and `has stopPolicy Discard` for work whose only point is its answer, which a stop drops; a service with both writes [a stop policy of its own](LANGUAGE_REFERENCE.md#a-stop-policy-of-your-own). `_ = spawn T.create()` is a one-shot. A message holds its service until it returns, so it never waits on another party (E3221). See [Owners and Handles](LANGUAGE_REFERENCE.md#owners-and-handles) and [Stopping a Service](LANGUAGE_REFERENCE.md#stopping-a-service).

```maxon
typealias Total = int(0 to 1000000)

typealias Totals = Array with Total

service Ledger has stopPolicy Drain
	var sum as Total

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	export function add(mutates self, value Total)
		self.sum = try self.sum + value otherwise self.sum
	end 'add'

	export function total() returns Total
		return self.sum
	end 'total'
end 'Ledger'

function main() returns ExitCode
	var squares = Totals.filled(10, value: 0)
	parallel (i, square) in squares.enumerated() 'square' // independent work, one element each
		square = try (i as Total) * (i as Total) otherwise 0
	end 'square'
	let ledger = spawn Ledger.create()
	for value in squares 'record'
		try ledger.add(value) otherwise panic("the ledger is running")
	end 'record'
	let total = try await ledger.total() otherwise 0
	print("{total}\n")
	ledger.stop()
	return 0
end 'main'
```

```stdout
285
```

---

## Program Structure

### Use Block Labels as Documentation

Block labels serve as inline documentation. Choose labels that describe the purpose of the block. A label may not repeat the label of an enclosing block or the name of the function that holds it (E2081).

```maxon
enum ValidationError implements Error
	invalidField
end 'ValidationError'

typealias Tokens = Array with Count

let MAX_BUFFER_SIZE = 4

function flush(mutates buffer Tokens)
	buffer.clear()
end 'flush'

function isValid(field Count) returns bool
	return field > 0
end 'isValid'

function validate(fields Tokens) throws ValidationError
	for (i, field) in fields.enumerated() 'validateFields'
		if not isValid(field) 'invalid'
			throw ValidationError.invalidField
		end 'invalid'
	end 'validateFields'
end 'validate'

function main() returns ExitCode
	var buffer = Tokens.create(0)
	var tokens = Tokens.create(0)
	var i = 0 as Count
	if buffer.count() >= MAX_BUFFER_SIZE 'flushWhenFull'
		flush(buffer)
	end 'flushWhenFull'
	while i < 3 'tokenize'
		tokens.push(i)
		i = i + 1
	end 'tokenize'
	try validate(tokens) otherwise ignore
	return 0
end 'main'
```
