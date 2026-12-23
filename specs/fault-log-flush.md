---
feature: fault-log-flush
status: experimental
keywords: [log, fault, stack-overflow, flush, panic]
category: runtime
---

# A fatal stack overflow leaves the records already logged

## Documentation

A `Logger` writes each record before its call returns, to the sink's stream, so a program that dies on a stack overflow or
on a hardware fault has already written every record it logged before the fatal path: each one stands ahead of the panic
line and the trace. No record is left queued for the fatal path to write out.

## Tests

<!-- test: an-error-logged-before-a-stack-overflow-is-written -->
A record the program logs before it overflows its stack is written first, and then the panic line and the trace: the record is on the stream before the call returns, so nothing is left queued for the fatal path to flush.
```maxon
typealias Depth = int(0 to i64.max)

function descend(depth Depth) returns Depth
	return try descend(try depth + 1 otherwise panic("out of range")) + 1 otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	let logger = Logger.console(LogLevel.info, stream: LogStream.standardError, format: LogLineFormat.text, options: LogOptions.create(addTime: false, addSource: false))
	logger.error("boom")
	let reached = descend(0)
	print("{reached}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
level=ERROR msg=boom
panic: stack overflow
Stack trace:
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  ...N left out...
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::main
```

<!-- test: an-error-logged-before-an-access-violation-is-written -->
<!-- tier: stdlib -->
The same holds on a hardware fault raised from a grown stack: the program recurses first, so the stack has grown by the time the fault is raised and the kernel's dispatch fits on every host. The record is written before the panic line. A fault whose dispatch lands below the stack's bottom is the named fatal error.
```maxon
typealias Integer = int(i64.min to i64.max)

function descend(depth Integer) returns Integer
	if depth == 0 'bottom'
		return 0
	end 'bottom'
	return try descend(depth - 1) + 1 otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	let logger = Logger.console(LogLevel.info, stream: LogStream.standardError, format: LogLineFormat.text, options: LogOptions.create(addTime: false, addSource: false))
	logger.error("boom")
	if descend(1000) != 1000 'grownWrongly'
		return 2
	end 'grownWrongly'
	__Builtins.forceSegfault()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
level=ERROR msg=boom
panic: nil pointer or invalid memory access
Stack trace:
  in export::main
```
