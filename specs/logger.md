---
feature: logger
status: experimental
keywords: [Log, Logger, LogLevel, LogAttr, LogSink, LogHandler, TextLogHandler, JsonLogHandler, slog, structured logging]
category: stdlib
---

# `Log` — structured logging, modelled on Go's `log/slog`

## Documentation

`Log.info("test")` needs no setup: the stdlib's `default LogSink` writes
`time=<RFC 3339 ms UTC> level=INFO msg=test` to stderr at level INFO. A `LogSink` pairs a `LogHandler`
service with its live `LogLevelVar`; `Log.setDefault(sink)` replaces both for every thread, and a `Logger`
keeps the sink it was built on and obeys that sink's level changes. A record below the level builds
nothing; a record is handed to the handler without waiting, and a panic or the program's exit writes every record handed over before it.

## Tests

<!-- test: log-info-needs-no-setup -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
<!-- unsupported-targets: wasm32-wasi -->
The program runs itself as a child whose only statement is `Log.info("test")`, and checks the SHAPE of the
child's stderr: the timestamp varies, so each digit is read as a digit and every other byte is pinned.
```maxon
function child() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("test")
	return 0
end 'child'

function shapeOf(text String) returns String
	var shape = ""
	for c in text 'eachCharacter'
		let spelled = "{c}"
		if "0123456789".contains(spelled) 'digit'
			shape.append("D")
		end 'digit' else 'other'
			shape.append(spelled)
		end 'other'
	end 'eachCharacter'
	return shape
end 'shapeOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	let argv = StringArray.create(0)
	argv.push("child")
	let config = Configuration.create(MxExecutable.path(me))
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("hidden")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.trace("hidden")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("shown")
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
An unnamed level prints relative to the named level at or below it, as slog does; a named level prints its
name. Filtering is by rank: at WARN, rank 2 is dropped and rank 6 is written.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.trace))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	let audit = LogLevel.named("AUDIT", rank: 2)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(LogLevel.create(2), message: "two")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(LogLevel.create(-6), message: "minusSix")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(audit, message: "audited")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(LogLevel.create(12), message: "twelve")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.warn)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(LogLevel.create(2), message: "twoAgain")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(audit, message: "auditedAgain")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.log(LogLevel.create(6), message: "six")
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
A text value is quoted when it holds a space, an `=`, a `"` or a control byte, with `Json.quote`'s escapes; a
float prints its shortest round-trip form; a group's attrs print with dotted keys.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("request", attrs: [LogAttr.string("path", value: "/a b"), LogAttr.int("status", value: 200), LogAttr.int("delta", value: -3), LogAttr.float("ratio", value: 0.5), LogAttr.bool("ok", value: true), LogAttr.group("req", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("bytes", value: 12)]), LogAttr.string("eq", value: "a=b"), LogAttr.string("said", value: "say \"hi\""), LogAttr.string("tabbed", value: "a\tb"), LogAttr.string("plain", value: "word")])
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
The same record through `JsonLogHandler`: one object per line, a group nested as an object.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let jsonLogHandler = spawn JsonLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(jsonLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("request", attrs: [LogAttr.string("path", value: "/a b"), LogAttr.int("status", value: 200), LogAttr.int("delta", value: -3), LogAttr.float("ratio", value: 0.5), LogAttr.bool("ok", value: true), LogAttr.group("req", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("bytes", value: 12)]), LogAttr.string("eq", value: "a=b"), LogAttr.string("said", value: "say \"hi\""), LogAttr.string("tabbed", value: "a\tb"), LogAttr.string("plain", value: "word")])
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
`withAttrs` binds attrs before the record's own; after `withGroup("req")` every following attr, bound or
passed, is qualified by `req`.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let base = Log.default().withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	base.info("served", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("status", value: 200)])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
The same loggers through `JsonLogHandler`: the group nests the attrs that follow it.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let jsonLogHandler = spawn JsonLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(jsonLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let base = Log.default().withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	base.info("served", attrs: [LogAttr.string("method", value: "GET"), LogAttr.int("status", value: 200)])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
With `addSource`, the record names the file and line of the call that logged it, in text and in JSON.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: true)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("first")
	//
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.warn("second")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.default().info("third")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.error("fourth")
	_ = Scheduler.quiesce()
	//
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let jsonOptions = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: true)
	let jsonLogHandler = spawn JsonLogHandler.create(jsonOptions)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(jsonLogHandler.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.info))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("fifth")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=INFO source=main.maxon:5 msg=first
level=WARN source=main.maxon:7 msg=second
level=INFO source=main.maxon:8 msg=third
level=ERROR source=main.maxon:9 msg=fourth
{"level":"INFO","source":{"file":"main.maxon","line":14},"msg":"fifth"}
```

<!-- test: a-group-level-override -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
A group's own level overrides the minimum for loggers in that group and for no other.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setGroupLevel("a", level: LogLevel.debug)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let a = Log.default().withGroup("a")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let b = Log.default().withGroup("b")
	a.debug("fromA")
	b.debug("fromB")
	b.info("infoFromB")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("ungrouped")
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

<!-- test: set-level-takes-effect-on-the-next-call -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
The level is live: the next call on any thread obeys a change, whether `main` made it or a handler did.
```maxon
service Tuner
	var tuned as Integer

	static function create() returns Self
		return Self{tuned: 0}
	end 'create'

	export function lower() returns Integer
		// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
		Log.setLevel(LogLevel.debug)
		self.tuned = self.tuned + 1
		return self.tuned
	end 'lower'
end 'Tuner'

function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("before")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.debug)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("after")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.info)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("restored")
	let tuner = spawn Tuner.create()
	let tuned = try await tuner.lower() otherwise 0
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("fromHandler")
	return tuned as ExitCode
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
`Log.groupLevel(g)` is the level in effect for group `g`: its own override, else the minimum.
```maxon
function report()
	print("a={Log.groupLevel("a").name()} b={Log.groupLevel("b").name()} min={Log.level().name()}\n")
end 'report'

function main() returns ExitCode
	report()
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setGroupLevel("a", level: LogLevel.debug)
	report()
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.warn)
	report()
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.clearGroupLevel("a")
	report()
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

<!-- test: concurrent-set-levels-lose-nothing -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
<!-- procs: 4 -->
Eight handlers each set a different group's level at once; every setter re-reads and retries until its
change lands, so no override is lost.
```maxon
service Setter
	let group as String
	let quiet as bool

	static function create(group String, quiet bool) returns Self
		return Self{group: group, quiet: quiet}
	end 'create'

	export function apply() returns Integer
		// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
		Log.setGroupLevel(self.group, level: LogLevel.warn if self.quiet else LogLevel.debug)
		return 1
	end 'apply'
end 'Setter'

typealias ApplyReplyArray = Array with Promise with Integer

function main() returns ExitCode
	var replies = ApplyReplyArray.create(0)
	for i in 0 upto 8 'spawnEach'
		let setter = spawn Setter.create("g{i}", quiet: i mod 2 == 1)
		replies.push(try setter.apply() otherwise panic("send apply"))
	end 'spawnEach'
	var applied = 0 as Integer
	for r in replies.drain() 'awaitEach'
		applied = applied + (await r)
	end 'awaitEach'
	for i in 0 upto 8 'reportEach'
		print("g{i}={Log.groupLevel("g{i}").name()}\n")
	end 'reportEach'
	return applied as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
8
```
```stdout
g0=DEBUG
g1=WARN
g2=DEBUG
g3=WARN
g4=DEBUG
g5=WARN
g6=DEBUG
g7=WARN
```

<!-- test: levels-belong-to-the-handler -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
Each sink carries its own `LogLevelVar`, so `setLevel` through a logger on one sink changes nothing a logger
on the other writes. `Scheduler.quiesce()` waits for `la`'s line, which orders the two handlers' output.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let optionsA = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	let textLogHandler = spawn TextLogHandler.create(optionsA)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.info))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let la = Log.default().withAttrs([LogAttr.string("via", value: "a")])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let optionsB = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	let textLogHandler2 = spawn TextLogHandler.create(optionsB)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler2.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.info))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let lb = Log.default().withAttrs([LogAttr.string("via", value: "b")])
	lb.setLevel(LogLevel.debug)
	la.debug("hidden")
	la.error("fromA")
	_ = Scheduler.quiesce()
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

<!-- test: a-logger-built-before-set-level-obeys-it -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let l = Log.default()
	l.debug("before")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.debug)
	l.debug("after")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=DEBUG msg=after
```

<!-- test: a-new-default-brings-its-own-levels -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
The new sink writes to stderr at DEBUG; a logger built on the old one keeps writing to stdout at INFO.
```maxon
function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let toStdout = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	let textLogHandler = spawn TextLogHandler.create(toStdout)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.info))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let old = Log.default().withAttrs([LogAttr.string("via", value: "old")])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let toStderr = LogHandlerOptions.create(LogStream.standardError, addTime: false, addSource: false)
	let textLogHandler2 = spawn TextLogHandler.create(toStderr)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler2.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.debug))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.debug("fresh")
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

<!-- test: handlers-log-without-a-handle -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
A handler logs through `Log` with no handle passed to it. Worker `a` is awaited before `b` starts, so `a`'s
record is queued first.
```maxon
service Worker
	let name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'

	export function work() returns Integer
		// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
		Log.info("working", attrs: [LogAttr.string("worker", value: self.name)])
		return 1
	end 'work'
end 'Worker'

function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: false)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	let a = spawn Worker.create("a")
	let doneA = try await a.work() otherwise 0
	let b = spawn Worker.create("b")
	let doneB = try await b.work() otherwise 0
	return (doneA + doneB) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
2
```
```stdout
level=INFO msg=working worker=a
level=INFO msg=working worker=b
```

<!-- test: registering-a-sink-reroutes-every-thread -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
A user handler implements `LogHandler`; once its sink is the default, records from `main` and from a worker's
handler both reach it.
```maxon
// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
service Collect implements LogHandler
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	export function handle(record frozen with LogRecord) returns bool
		self.count = self.count + 1
		print("collected {self.count}: {record.level.name()} {record.message}\n")
		return true
	end 'handle'
end 'Collect'

service Worker
	var runs as Integer

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function work() returns Integer
		self.runs = self.runs + 1
		// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
		Log.info("fromWorker")
		return self.runs
	end 'work'
end 'Worker'

function main() returns ExitCode
	let collect = spawn Collect.create()
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(collect.handle, levels: LogLevelVar.create(LogLevels.minimum(LogLevel.info))))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("fromMain")
	let worker = spawn Worker.create()
	let runs = try await worker.work() otherwise 0
	return runs as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```
```stdout
collected 1: INFO fromMain
collected 2: INFO fromWorker
```

<!-- test: an-error-logged-before-the-program-exits-is-written -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
<!-- unsupported-targets: wasm32-wasi -->
The child logs three records, then `Log.error`, then returns a failing exit code. The program's exit lets the
handler write what was handed to it, so all four lines reach the child's stderr and the child's exit code is
the one it returned.
```maxon
function child() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("one")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("two")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("three")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.error("boom")
	return 5
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	let argv = StringArray.create(0)
	argv.push("child")
	let config = Configuration.create(MxExecutable.path(me))
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise return 3
	if run.exitCode() != 5 'wrongExit'
		print("child exited {run.exitCode()}\n")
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
```
```exitcode
0
```
```stdout
ok
```

<!-- test: an-error-logged-before-a-panic-is-written -->
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
<!-- unsupported-targets: wasm32-wasi -->
The child logs three records, then `Log.error`, then panics. The panic first lets the handler write what was
handed to it, and the handler's mailbox is FIFO, so all four lines precede the panic on the child's stderr.
```maxon
function child()
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("one")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("two")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.info("three")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.error("boom")
	panic("after")
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		child()
		return 0
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	let argv = StringArray.create(0)
	argv.push("child")
	let config = Configuration.create(MxExecutable.path(me))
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
<!-- skip: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon) -->
A program adds its own level helper to `Log` and `Logger` by extension, forwarding its caller's location, so
the record names the line that called the helper; the level filters it by rank.
```maxon
// --- file: main.maxon
function auditLevel() returns LogLevel
	return LogLevel.named("AUDIT", rank: 2)
end 'auditLevel'

// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
extension Log
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	public static function audit(message String, attrs LogAttrArray = LogAttrArray.create(0), file String = __file__, line SourceLineNumber = __line__)
		// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
		Log.log(auditLevel(), message: message, attrs: attrs, file: file, line: line)
	end 'audit'
end 'Log'

// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
extension Logger
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	public function audit(message String, attrs LogAttrArray = LogAttrArray.create(0), file String = __file__, line SourceLineNumber = __line__)
		self.log(auditLevel(), message: message, attrs: attrs, file: file, line: line)
	end 'audit'
end 'Logger'

function main() returns ExitCode
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let options = LogHandlerOptions.create(LogStream.standardOutput, addTime: false, addSource: true)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let levels = LogLevelVar.create(LogLevels.minimum(LogLevel.info))
	let textLogHandler = spawn TextLogHandler.create(options)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setDefault(LogSink.create(textLogHandler.handle, levels: levels))
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.audit("static")
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	let logger = Log.default().withAttrs([LogAttr.string("via", value: "logger")])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	logger.audit("instance", attrs: [LogAttr.int("n", value: 1)])
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.setLevel(LogLevel.warn)
	// TODO: language difference: logging has no program-wide default; the log library is minimaxon's own (README, Where it differs from Maxon)
	Log.audit("dropped")
	logger.audit("droppedToo")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
level=AUDIT source=main.maxon:21 msg=static
level=AUDIT source=main.maxon:23 msg=instance via=logger n=1
```
