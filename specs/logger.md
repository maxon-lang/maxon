---
feature: logger
status: experimental
keywords: [Logger, LogRoot, LogLevel, LogAttr, LogOptions, LogWriter, slog, structured logging]
category: stdlib
---

# `Logger` — structured logging, modelled on Go's `log/slog`

## Documentation

A program makes its loggers and passes them: `Logger.console()` writes `level=INFO msg=test` lines to standard output from
INFO, and a `LogRoot` makes loggers over named sinks, each with its own levels and format. A logger carries its own copy of its
floor, so `setLevel` changes that logger's next call and no other logger's; a root's change reaches a logger made after it, or
one that is handed the new table. A record below the floor builds nothing, and a record is written whole before its call
returns, so a panic or the program's exit leaves every record logged before it written.

## Tests

<!-- test: a-console-record-to-stderr-has-the-logfmt-shape -->

The program runs itself as a child whose only statement logs `test` through a console logger on standard error, and checks the SHAPE of the child's stderr: the timestamp varies, so each digit is read as a digit and every other byte is pinned.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	let log = Logger.console(stream: LogStream.standardError)
	log.info("test")
	return 0
end 'child'

function shapeOf(text String) returns String
	var shape = ""
	for c in text 'eachCharacter'
		let spelled = "{c}"
		if "0123456789".contains(spelled) 'digit'
			shape = "{shape}D"
		end 'digit' else 'other'
			shape = "{shape}{spelled}"
		end 'other'
	end 'eachCharacter'
	return shape
end 'shapeOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise return 3
	if not run.succeeded() 'childFailed'
		return 4
	end 'childFailed'
	if shapeOf(run.stderr) != "time=DDDD-DD-DDTDD:DD:DD.DDDZ level=INFO msg=test\n" 'shape'
		print("unexpected stderr: {run.stderr}")
		return 1
	end 'shape'
	print("ok\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: a-disabled-level-writes-nothing -->
A call below the logger's floor writes nothing: a console logger's floor is INFO, so `debug` and `trace` are dropped and `info` is written.
```maxon
function main() returns ExitCode
	let log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	log.debug("hidden")
	log.trace("hidden")
	log.info("shown")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO msg=shown
```

<!-- test: a-custom-level -->
An unnamed level prints relative to the named level at or below it, as slog does; a named level prints its
name. Filtering is by rank: at WARN, rank 2 is dropped and rank 6 is written.
```maxon
function main() returns ExitCode
	var log = Logger.console(level: LogLevel.trace, options: LogOptions.create(addTime: false, addSource: false))
	let audit = LogLevel.named("AUDIT", rank: 2)
	log.log(LogLevel.create(2), message: "two")
	log.log(LogLevel.create(-6), message: "minusSix")
	log.log(audit, message: "audited")
	log.log(LogLevel.create(12), message: "twelve")
	log.setLevel(LogLevel.warn)
	log.log(LogLevel.create(2), message: "twoAgain")
	log.log(audit, message: "auditedAgain")
	log.log(LogLevel.create(6), message: "six")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO+2 msg=two
level=DEBUG-2 msg=minusSix
level=AUDIT msg=audited
level=ERROR+4 msg=twelve
level=WARN+2 msg=six
```

<!-- test: typed-attrs-in-text -->
A text value is quoted when it holds a space, an `=`, a `"` or a control byte, with `Json.quote`'s escapes; a
float prints its shortest round-trip form; a group's attrs print with dotted keys.
```maxon
function main() returns ExitCode
	let log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	log.info("request", attrs: [LogAttr.string("path", value: "/a b"), LogAttr.int("status", value: 200), LogAttr.int("delta", value: -3), LogAttr.float("ratio", value: 0.5), LogAttr.bool("ok", value: true), LogAttr.group("req", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("bytes", value: 12)]), LogAttr.string("eq", value: "a=b"), LogAttr.string("said", value: "say \"hi\""), LogAttr.string("tabbed", value: "a\tb"), LogAttr.string("plain", value: "word")])
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO msg=request path="/a b" status=200 delta=-3 ratio=0.5 ok=true req.method=GET req.bytes=12 eq="a=b" said="say \"hi\"" tabbed="a\tb" plain=word
```

<!-- test: typed-attrs-in-json -->
The same record as a JSON logger writes it: one object per line, a group nested as an object.
```maxon
function main() returns ExitCode
	let log = Logger.console(format: LogLineFormat.json, options: LogOptions.create(addTime: false, addSource: false))
	log.info("request", attrs: [LogAttr.string("path", value: "/a b"), LogAttr.int("status", value: 200), LogAttr.int("delta", value: -3), LogAttr.float("ratio", value: 0.5), LogAttr.bool("ok", value: true), LogAttr.group("req", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("bytes", value: 12)]), LogAttr.string("eq", value: "a=b"), LogAttr.string("said", value: "say \"hi\""), LogAttr.string("tabbed", value: "a\tb"), LogAttr.string("plain", value: "word")])
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{"level":"INFO","msg":"request","path":"/a b","status":200,"delta":-3,"ratio":0.5,"ok":true,"req":{"method":"GET","bytes":12},"eq":"a=b","said":"say \"hi\"","tabbed":"a\tb","plain":"word"}
```

<!-- test: with-attrs-and-with-group -->
`withAttrs` binds attrs before the record's own; after `withGroup("req")` every following attr, bound or
passed, is qualified by `req`.
```maxon
function main() returns ExitCode
	let log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	let base = log.withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	base.info("served", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("status", value: 200)])
	base.withAttrs([LogAttr.int("id", value: 7)]).info("again")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO msg=served service=api req.method=GET req.status=200
level=INFO msg=again service=api req.id=7
```

<!-- test: with-attrs-and-with-group-in-json -->
The same loggers as a JSON logger writes them: the group nests the attrs that follow it.
```maxon
function main() returns ExitCode
	let log = Logger.console(format: LogLineFormat.json, options: LogOptions.create(addTime: false, addSource: false))
	let base = log.withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	base.info("served", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("status", value: 200)])
	base.withAttrs([LogAttr.int("id", value: 7)]).info("again")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{"level":"INFO","msg":"served","service":"api","req":{"method":"GET","status":200}}
{"level":"INFO","msg":"again","service":"api","req":{"id":7}}
```

<!-- test: add-source-names-the-callers-line -->
With `addSource`, the record names the file and line of the call that logged it, in text and in JSON.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	let options = LogOptions.create(addTime: false, addSource: true)
	let log = Logger.console(options: options.clone())
	log.info("first")
	//
	log.warn("second")
	log.info("third")
	log.error("fourth")
	//
	let json = Logger.console(format: LogLineFormat.json, options: options)
	json.info("fifth")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO source=main.maxon:4 msg=first
level=WARN source=main.maxon:6 msg=second
level=INFO source=main.maxon:7 msg=third
level=ERROR source=main.maxon:8 msg=fourth
{"level":"INFO","source":{"file":"main.maxon","line":11},"msg":"fifth"}
```

<!-- test: a-group-level-override -->
A group's own level overrides the sink's minimum for loggers in that group and for no other.
```maxon
function main() returns ExitCode
	var root = LogRoot.create()
	try root.addConsole("console", format: LogFormat.text(LogOptions.create(addTime: false, addSource: false))) otherwise panic("addConsole")
	try root.setGroupLevel("console", group: "a", level: LogLevel.debug) otherwise panic("setGroupLevel")
	let a = root.logger(group: "a")
	let b = root.logger(group: "b")
	let ungrouped = root.logger()
	a.debug("fromA")
	b.debug("fromB")
	b.info("infoFromB")
	ungrouped.debug("ungrouped")
	_ = try root.end() otherwise panic("end")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=DEBUG msg=fromA
level=INFO msg=infoFromB
```

<!-- test: a-level-change-takes-effect-on-the-next-call-of-its-logger -->
A level change takes effect on the next call of the logger it was made on, whether `main` made it or a service did on its own logger. A logger carries its own copy of its floor, so the change reaches no other logger: the `log` `main` keeps writes from INFO after the service lowered its own.
```maxon
service Tuner has stopPolicy Drain
	var log as Logger
	var tuned as Integer

	static function create(consumes log Logger) returns Self
		return Self{log: log, tuned: 0}
	end 'create'

	export function lower(mutates self) returns Integer
		self.log.setLevel(LogLevel.debug)
		self.log.debug("fromHandler")
		self.tuned = try self.tuned + 1 otherwise panic("out of range")
		return self.tuned
	end 'lower'
end 'Tuner'

function main() returns ExitCode
	var log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	log.debug("before")
	log.setLevel(LogLevel.debug)
	log.debug("after")
	log.setLevel(LogLevel.info)
	log.debug("restored")
	let tuner = spawn Tuner.create(log.withLevel(LogLevel.info))
	let tuned = try await tuner.lower() otherwise 0
	tuner.stop()
	log.debug("untouched")
	return try tuned as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```
```stdout
level=DEBUG msg=after
level=DEBUG msg=fromHandler
```

<!-- test: set-level-for-one-group-leaves-the-others -->
`levels.groupLevel(g)` is the level in effect for group `g`: its own override, else the minimum.
```maxon
function report(levels LogLevels)
	print("a={levels.groupLevel("a").name()} b={levels.groupLevel("b").name()} min={levels.level().name()}\n")
end 'report'

function main() returns ExitCode
	var levels = LogLevels.minimum(LogLevel.info)
	report(levels)
	levels = levels.withGroupLevel("a", level: LogLevel.debug)
	report(levels)
	levels = levels.withLevel(LogLevel.warn)
	report(levels)
	levels = levels.withoutGroupLevel("a")
	report(levels)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=INFO b=INFO min=INFO
a=DEBUG b=INFO min=INFO
a=DEBUG b=WARN min=WARN
a=WARN b=WARN min=WARN
```

<!-- test: a-level-set-through-one-logger-changes-nothing-another-logger-writes -->
Each logger carries its own floor, so `setLevel` on one changes nothing another logger writes.
```maxon
function main() returns ExitCode
	let options = LogOptions.create(addTime: false, addSource: false)
	let la = Logger.console(options: options.clone()).withAttrs([LogAttr.string("via", value: "a")])
	var lb = Logger.console(options: options).withAttrs([LogAttr.string("via", value: "b")])
	lb.setLevel(LogLevel.debug)
	la.debug("hidden")
	la.error("fromA")
	lb.debug("shown")
	if la.enabled(LogLevel.debug) or not lb.enabled(LogLevel.debug) 'levels'
		return 1
	end 'levels'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=ERROR msg=fromA via=a
level=DEBUG msg=shown via=b
```

<!-- test: a-logger-built-before-a-root-level-change-keeps-its-floor -->
A logger carries its own copy of its floor: a level the root changes afterwards reaches loggers made after it, and the logger made before it keeps the floor it had.
```maxon
function main() returns ExitCode
	var root = LogRoot.create()
	try root.addConsole("console", format: LogFormat.text(LogOptions.create(addTime: false, addSource: false))) otherwise panic("addConsole")
	let before = root.logger()
	before.debug("before")
	try root.setLevel("console", level: LogLevel.debug) otherwise panic("setLevel")
	before.debug("stale")
	let after = root.logger()
	after.debug("fresh")
	_ = try root.end() otherwise panic("end")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=DEBUG msg=fresh
```

<!-- test: loggers-on-different-streams-keep-their-own-levels -->
A logger writes to the stream and from the level it was made with: the one that writes to stderr at DEBUG and the one that writes to stdout at INFO do not affect each other.
```maxon
function main() returns ExitCode
	let options = LogOptions.create(addTime: false, addSource: false)
	let old = Logger.console(options: options.clone()).withAttrs([LogAttr.string("via", value: "old")])
	let fresh = Logger.console(level: LogLevel.debug, stream: LogStream.standardError, options: options)
	fresh.debug("fresh")
	old.debug("stale")
	old.info("kept")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO msg=kept via=old
```
```stderr
level=DEBUG msg=fresh
```

<!-- test: a-custom-writer-receives-the-records-of-every-thread-that-logs-to-its-root -->
A user writer implements `LogWriter`; once its sink is on the root, records from `main` and from a worker's logger of the same root both reach it, each whole.
```maxon
type Collect implements LogWriter
	var kept as ByteArray

	static function create() returns Collect
		return Collect{kept: ByteArray.create(0)}
	end 'create'

	function write(mutates self, bytes ByteArray)
		self.kept.append(bytes.clone())
	end 'write'

	function finish(consumes self)
		print("{String.from(self.kept)}")
	end 'finish'
end 'Collect'

service Worker has stopPolicy Drain
	var log as Logger
	var runs as Integer

	static function create(consumes log Logger) returns Self
		return Self{log: log, runs: 0}
	end 'create'

	export function work(mutates self) returns Integer
		self.runs = try self.runs + 1 otherwise panic("out of range")
		self.log.info("fromWorker")
		return self.runs
	end 'work'
end 'Worker'

function main() returns ExitCode
	var root = LogRoot.create()
	try root.addWriter("collect", writer: Collect.create(), format: LogFormat.text(LogOptions.create(addTime: false, addSource: false))) otherwise panic("addWriter")
	let log = root.logger()
	log.info("fromMain")
	let worker = spawn Worker.create(root.logger())
	let runs = try await worker.work() otherwise 0
	worker.stop()
	_ = try root.end() otherwise panic("end")
	return try runs as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```
```stdout
level=INFO msg=fromMain
level=INFO msg=fromWorker
```

<!-- test: an-error-logged-before-the-program-exits-is-written -->
The child logs three records, then `log.error`, then returns a failing exit code. Each record is written before its call
returns, so all four lines reach the child's stderr and the child's exit code is the one it returned.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	let log = Logger.console(stream: LogStream.standardError)
	log.info("one")
	log.info("two")
	log.info("three")
	log.error("boom")
	return 5
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise return 3
	if not run.status.exitedWith(5) 'wrongExit'
		print("child exited {codeOfExit(run.status)}\n")
		return 1
	end 'wrongExit'
	let expected = [" level=INFO msg=one", " level=INFO msg=two", " level=INFO msg=three", " level=ERROR msg=boom"]
	let lines = run.stderr.split("\n")
	for (iter, suffix) in expected.enumerated() 'eachExpected'
		let line = try lines.get(iter) otherwise 'short'
			print("stderr ended early: {run.stderr}")
			return 1
		end 'short'
		if not line.startsWith("time=") or not line.endsWith(suffix) 'mismatch'
			print("line {iter} was: {line}\n")
			return 1
		end 'mismatch'
	end 'eachExpected'
	print("ok\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: an-error-logged-before-a-panic-is-written -->
The child logs three records, then `log.error`, then panics. Each record is written before its call returns, so all four
lines precede the panic on the child's stderr.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child()
	let log = Logger.console(stream: LogStream.standardError)
	log.info("one")
	log.info("two")
	log.info("three")
	log.error("boom")
	panic("after")
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		child()
		return 0
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise return 3
	let expected = [" level=INFO msg=one", " level=INFO msg=two", " level=INFO msg=three", " level=ERROR msg=boom"]
	let lines = run.stderr.split("\n")
	for (iter, suffix) in expected.enumerated() 'eachExpected'
		let line = try lines.get(iter) otherwise 'short'
			print("stderr ended early: {run.stderr}")
			return 1
		end 'short'
		if not line.startsWith("time=") or not line.endsWith(suffix) 'mismatch'
			print("line {iter} was: {line}\n")
			return 1
		end 'mismatch'
	end 'eachExpected'
	print("ok\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: an-extension-adds-a-custom-level-helper -->
A program adds its own level helper to `Logger` by extension, forwarding its caller's location, so
the record names the line that called the helper; the level filters it by rank.
```maxon
// --- file: main.maxon
function auditLevel() returns LogLevel
	return LogLevel.named("AUDIT", rank: 2)
end 'auditLevel'

extension Logger
	public function audit(message String, attrs LogAttrs = LogAttrs.create(0), file String = __file__, line SourceLineNumber = __line__)
		self.log(auditLevel(), message: message, attrs: attrs, file: file, line: line)
	end 'audit'
end 'Logger'

function main() returns ExitCode
	var logger = Logger.console(options: LogOptions.create(addTime: false, addSource: true)).withAttrs([LogAttr.string("via", value: "logger")])
	logger.audit("instance", attrs: [LogAttr.int("n", value: 1)])
	logger.setLevel(LogLevel.warn)
	logger.audit("droppedToo")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=AUDIT source=main.maxon:13 msg=instance via=logger n=1
```

<!-- test: error.a-custom-log-writer-whose-write-is-ambiguous-is-refused-once -->
<!-- tier: stdlib -->
The sink's write calls its writer's own `write`. Where two extensions add one to the writer, the call is refused as
ambiguous, and not again as a writer with no write.
```maxon
interface Counted
	function count() returns Count
end 'Counted'

interface Sized
	function size() returns Count
end 'Sized'

extension Counted
	function write(mutates self, bytes ByteArray)
		_ = bytes.count()
	end 'write'
end 'Counted'

extension Sized
	function write(mutates self, bytes ByteArray)
		_ = bytes.count()
	end 'write'
end 'Sized'

type Loud implements Counted, Sized
	var n as Count

	static function create() returns Loud
		return Loud{n: 0}
	end 'create'

	function count() returns Count
		return self.n
	end 'count'

	function size() returns Count
		return self.n
	end 'size'
end 'Loud'

typealias LoudSink = __LogSink with Loud

function main() returns ExitCode
	LoudSink.write(LoudSink.open(Loud.create()), bytes: "x".toByteArray())
	return 0
end 'main'
```
```maxoncstderr
error E3942: specs/logger/error.a-custom-log-writer-whose-write-is-ambiguous-is-refused-once.maxon:41:11: 'Loud.write' is ambiguous here: an extension of Counted in the program staged at the library's root and an extension of Sized in the program staged at the library's root both add 'write' to 'Loud', and the program staged at the library's root sees both; a call cannot name the method through its module, so rename or remove one of the two
```

<!-- test: a-custom-log-writer-of-another-module-is-met-by-its-private-write -->
<!-- tier: stdlib -->
The sink's write calls its writer's own `write`, a requirement of the sink's protocol and no call that the sink's module writes: a
`write` that the writer's module leaves unexported meets it, as a private method of another module's type meets a conformance.
```maxon
// --- file: lib/lib.maxon
export type Recent
	export var kept as ByteArray

	export static function create() returns Recent
		return Recent{kept: ByteArray.create(0)}
	end 'create'

	function write(mutates self, bytes ByteArray)
		self.kept.append(bytes.clone())
	end 'write'
end 'Recent'

// --- file: main.maxon
typealias RecentSink = __LogSink with lib.Recent

function main() returns ExitCode
	let sink = __ManagedLogSink.holding(RecentSink.open(lib.Recent.create()))
	RecentSink.write(sink.id(), bytes: "one|".toByteArray())
	RecentSink.write(sink.id(), bytes: "two|".toByteArray())
	let back = RecentSink.take(sink.id())
	print("kept: {String.from(back.kept)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
kept: one|two|
```
