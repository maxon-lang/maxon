---
title: Files, Processes & I/O
description: Files, paths, directories, the console, command-line arguments, logging, processes, and shared memory.
sidebar:
  order: 4
---

## File

`File` reads, writes, renames, deletes and inspects files. Every method is static and takes a
[FilePath](#filepath). On Windows a path of any length works, past the legacy 260-unit limit included.

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `File.readText(path FilePath)` | `String` | `FileAccessError` | The whole file as text, read to its end — bytes appended while it is read are included. |
| `File.readBinary(path FilePath)` | `ByteArray` | `FileAccessError` | The whole file as bytes, read the same way. |
| `File.openRead(path FilePath)` | `FileStreamReader` | `FileAccessError` | Open the file for reading through a [StreamReader](#stream): lines, exact byte counts and the rest of the file. A read that fails throws `StreamError.failed`. `reader.source.close()` closes the file early. |
| `File.writeText(path FilePath, content String, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. |
| `File.createText(path FilePath, content String)` | — | `FileWriteError` | Create a file that must not exist yet, then write. An existing file is `alreadyExists` and is left as it was. A failed write deletes the new file and throws the write's error; when that delete fails too, it throws `partialFileLeft`. |
| `File.writeBinary(path FilePath, content ArrayView with Byte, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. A `ByteArray` is given as a whole view, and a slice of one writes just that slice. |
| `File.exists(path FilePath)` | `bool` | — | True when a file exists at `path`. |
| `File.delete(path FilePath)` | — | `FileAccessError` | Delete a file. On Windows an executable that a process runs, or ran a moment ago, is `busy`: Windows releases an ended process's image a moment after the process's end, with no signal of it, so `Directory.removeTree(path, waitForBusy:)` removes one that has just run. |
| `File.rename(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file, replacing any existing destination in one step, so a reader of `to` never sees a partly written file. |
| `File.renameNew(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file to a destination that must not exist. An existing `to` is `alreadyExists` and is left as it was; the check and the move are one step, so of several processes renaming onto one path exactly one succeeds. |
| `File.info(path FilePath)` | `FileInfo` | `FileAccessError` | Size, timestamps and attributes, from one OS call. |
| `File.mode(path FilePath)` | `FileMode` | `FileAccessError` | The kind (a `FileKind`) and the permission bits (`FilePermissions`) of the file, of what a symbolic link names, as Go's `os.Stat` reads them. |
| `File.linkMode(path FilePath)` | `FileMode` | `FileAccessError` | The same, of a symbolic link itself, as Go's `os.Lstat` reads them. |
| `File.setTimes(path FilePath, accessedTime: Timestamp, modifiedTime: Timestamp)` | — | `FileAccessError` | Set the times the file was last read and last written, to the file system's resolution, as Go's `os.Chtimes`. |

### Types

| Type | Definition |
|------|------------|
| `FileSize` | `int(0 to u64.max)` — bytes |
| `Timestamp` | a record of `seconds` (`UnixSeconds`, negative before 1970) and `nanos` (`NanosOfSecond`): a moment on the file system's clock |
| `FileCreatedTime` | a union: `time(stamp Timestamp)`, or `notReported` where the system records no birth time |
| `FileStamp` | a union: `absent`, or `present(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime)`; `FileStamp.of(path)` reads it with `File.info`, a missing file or a directory `absent`, and throws `FileAccessError`; `exists()` is whether it is `present`, `changedSince(read)` whether it differs from an earlier stamp |
| `ByteArray` | `Array with Byte` |

`FileInfo` has read-only fields and a factory, `FileInfo.create(size, modifiedTime:, createdTime:,
accessedTime:, isDirectory:, isReadOnly:)`:

| Field | Type | Description |
|-------|------|-------------|
| `size` | `FileSize` | Size in bytes |
| `modifiedTime` | `Timestamp` | Last modification |
| `createdTime` | `FileCreatedTime` | Creation, where the system records it |
| `accessedTime` | `Timestamp` | Last access |
| `isDirectory` | `bool` | The path is a directory |
| `isReadOnly` | `bool` | The file is read-only |

A `Timestamp` holds the nanoseconds the file system gives (multiples of 100 ns on Windows). It is `Equatable` and
`Comparable` by its seconds and then its nanoseconds, and interpolates as the lossless decimal `1600000000.000000500`.
`Timestamp.create(seconds, nanos:)`, `Timestamp.fromUnixSeconds(seconds)` and `Timestamp.fromUnixNanos(nanos)` make one;
`unixSeconds()` reads its whole seconds and `unixNanos()` its nanoseconds since 1970, which throws `ArithmeticError` more than
about 292 years from 1970.

`FilePermission` is `normal` (0666) or `executable` (0755 on Unix).

Reading, deleting and inspecting a file throw `FileAccessError`; writing and renaming throw enums of their own. They share these cases:

| Case | Thrown when |
|------|-------------|
| `notFound` | The file, or a directory on its path, does not exist |
| `accessDenied` | The operating system refuses access to the path |
| `busy` | Another process holds the file open in a way that excludes this operation |
| `failed` | Any other failure |

On every target a path holding a NUL byte is a missing file: each operation on it answers as it does for a
file that is not there, and the file named by the bytes before the NUL is left as it was.

| Error enum | Cases |
|------------|-------|
| `FileAccessError` | `notFound`, `accessDenied`, `busy`, `failed` |
| `FileWriteError` | `failed`, `notFound`, `accessDenied`, `alreadyExists`, `busy`, `partialFileLeft` |
| `FileRenameError` | `failed`, `notFound`, `accessDenied`, `busy`, `alreadyExists` |

`alreadyExists` comes only from `File.createText` and `File.renameNew`, and `partialFileLeft` only from
`File.createText`. Every one of these enums has
`failure()`, which returns the cause as a `FileFailure` — `notFound`, `accessDenied`, `alreadyExists`, `busy`
or `failed` (`partialFileLeft` gives `failed`) — so one `match` handles the causes of any file operation.

```maxon
function main() returns ExitCode
	let dir = FilePath from "scratch"
	try Directory.createAll(dir) otherwise panic("cannot make {dir}")
	let notes = dir.join("notes.txt")
	try File.writeText(notes, content: "hello") otherwise panic("cannot write {notes}")
	let text = try File.readText(notes) otherwise ""
	let info = try File.info(notes) otherwise panic("just written")
	print("{text} {info.size} {info.isDirectory}\n")
	let moved = dir.join("moved.txt")
	try File.rename(notes, to: moved) otherwise panic("rename failed")
	print("{File.exists(notes)} {File.exists(moved)}\n")
	try File.delete(moved) otherwise panic("delete failed")
	let gone = try File.readText(moved) otherwise "no such file"
	print("{gone}\n")
	return 0
end 'main'
```

Output: `hello 5 false`, `false true`, `no such file`.

## FilePath

`FilePath` is a filesystem path. On Linux and macOS `/` is the one separator and `\` is a byte of a name, which
construction, every method, `File` and `Directory` keep; on Windows both `\` and `/` separate, and construction writes
each as `\`. Construction accepts `file://` URLs, which are converted to paths with their percent escapes decoded
(`file:///tmp/a%20b` is `/tmp/a b`, and `%5C` is a `\`). It implements `Equatable`, `Hashable`,
`Stringable` and `InitableFromStringLiteral`. Equality and hashing follow the host filesystem:
case-insensitive on Windows, byte-exact elsewhere. A path of any length is a valid `FilePath`, and on
Windows every `File` and `Directory` method takes it, and so does a `Subprocess` start of the program it names: the runtime resolves a relative path, or one of 248
units or more, with the operating system and hands it the extended form (`\\?\`, or `\\?\UNC\` for a
network path), so `.`, `..`, `/` and repeated separators name the same entry at every length. A path
already spelled `\\?\` or `\\.\` is passed as written.

### Construction

| Member | Returns | Description |
|--------|---------|-------------|
| `FilePath from "a/b.txt"` | `FilePath` | From a literal; an invalid path panics. |
| `FilePath.from(path String)` | `FilePath` | Throws `FilePathError.invalidCharacter` on Windows for a control character (NUL included) or one of `< > " \| ? *`, `notFileURL` for a URL whose scheme is other than `file`, or `malformedURL` for text holding `://` that `URL.parse` refuses. |
| `FilePath.empty()` | `FilePath` | The empty path. |
| `FilePath.separator()` | `String` | The host separator. |
| `FilePath.isSeparator(byte Byte)` | `bool` | Whether `byte` separates a path's names on this host: `/` on Linux and macOS, `\` or `/` on Windows. |
| `FilePath.rootLengthOf(spelling String)` | `BytePos` | How many leading bytes of `spelling` are its root: every leading `/` on Linux and macOS; on Windows `C:\`, a drive-relative `C:`, a UNC `\\server\share\` or a leading `\`. |
| `FilePath.joinedSpelling(base String, name String)` | `String` | `name` joined onto `base`: an empty `base` gives `name` and `.` gives `./name`; the separators ending `base` after its root are dropped and one is written, and a `base` that is only a root is followed directly by `name`. On Windows each `/` of `name` is written as `\`. `name` is not cleaned and no `..` is folded. |
| `FilePath.toSlash(path String)` | `String` | `path` with each host separator written as `/`, as Go's `filepath.ToSlash`. Only the host's separator is replaced: on Linux and macOS the text comes back unchanged, so a `\` in a file name is kept. |
| `FilePath.fromSlash(path String)` | `String` | `path` with each `/` written as the host separator, as Go's `filepath.FromSlash`; unchanged on Linux and macOS. |
| `path` | field, `String` | The text, its separators written as `\` on Windows. |

### Components

| Member | Returns | Description |
|--------|---------|-------------|
| `filename()` | `String` | The last component (the whole path when there is no separator). |
| `fileExtension()` | `String` | The extension with its dot, or `""`. A leading dot is not an extension (`.gitignore` has none). |
| `stem()` | `String` | The filename without its extension. |
| `parent()` | `FilePath` | The containing directory. A path directly under a root gives that root, spelled as one (`/foo` gives `/`, `C:\foo` gives `C:\`), so walking upwards keeps answering absolute paths. Throws `FilePathError.noParent` for a root and for a relative path with no separator. |

### Building paths

| Member | Returns | Description |
|--------|---------|-------------|
| `join(component String)` | `FilePath` | `FilePath.joinedSpelling(path, name: component)` as a path. |
| `joinPath(component FilePath)` | `FilePath` | Append another path. |
| `changeExtension(newExt String)` | `FilePath` | Replace or add an extension; include the dot (`".exe"`). |
| `anchoredAt(base FilePath)` | `FilePath` | A relative path joined onto `base`, or an absolute path kept. Only what cannot change the file named is folded — `.` components, repeated separators and a trailing one — and every `..` is left for the filesystem, so through a symbolic link it names the file the spelling names. On Windows a drive-relative path (`C:foo`) is joined onto a `base` rooted on the same drive; against any other `base` it stays drive-relative, because it names that drive's current directory. |
| `resolve(base FilePath)` | `FilePath` | `anchoredAt(base)`, then folded as `normalize()` folds it — lexically, so a `..` after a symbolic link cancels the link's name. |
| `resolvedPhysically()` | `FilePath` | The path's one physical spelling, which the filesystem answers: every symbolic link along it is followed, every `..` is taken against the directory the walk has reached, and a relative path is taken against the working directory. Two spellings of one file answer the same path, so it is the path to key a cache or a lock by; the lexical `normalize()` gives each spelling a key of its own. On Windows the `\\?\` prefix is dropped and a network path comes back as `\\server\share\…`; a volume reachable only as `\\?\Volume{…}\` throws `failed`. Throws `PathResolveError.notFound` when the path names nothing, `accessDenied` when the process may not look it up, and `failed` for any other refusal, which on Linux includes an unmounted `/proc`. Refused on `wasm32-wasi` with E3104 ([Target support](/docs/stdlib/#target-support)). |
| `relativeTo(base FilePath)` | `FilePath` | The part after `base`, matched by `comparisonSpelling()`. Throws `FilePathError.noParent` when the path is not inside `base`. |
| `normalize()` | `FilePath` | The path folded lexically, without asking the filesystem: `.` components removed, each `..` cancelling the component before it, repeated separators collapsed and a trailing one dropped. A `..` above an absolute path's root is dropped; a leading one in a relative path is kept. A relative path that folds away entirely is `.`. |
| `toString()` | `String` | The path text. |

### Queries

| Member | Returns | Description |
|--------|---------|-------------|
| `isEmpty()` | `bool` | The path is `""`. |
| `isAbsolute()` | `bool` | On Windows a drive path (`C:\`), a UNC path (`\\server`) or a rooted path (`\dir`); a leading `/` elsewhere. |
| `isRelative()` | `bool` | Not absolute. |
| `isInside(dir FilePath)` | `bool` | The path equals `dir` or lies beneath it, compared by whole components (`/foo/bar` is not inside `/foo/ba`). |
| `startsWith(prefix FilePath)` | `bool` | Component-wise prefix test of `comparisonSpelling()`. |
| `equals(other FilePath)`, `hash()` | | Host filesystem semantics: they compare `comparisonSpelling()`. |
| `comparisonSpelling()` | `String` | The path as the host compares paths: lower-cased on Windows, as written on macOS and Linux. `equals`, `hash`, `isInside`, `startsWith` and `relativeTo` compare this spelling, so it is the one to key a map or a digest by. |
| `FilePath.canonicalForCompare(s String)` | `String` | Text in the spelling `comparisonSpelling()` gives a path: lower-cased on Windows, as written on macOS and Linux. It is for a path held as a `String` that is not made a `FilePath`. |

```maxon
enum FilePathError implements Error
	invalidCharacter
	notFileURL
	malformedURL
	noParent
end 'FilePathError'
```

```maxon
enum PathResolveError implements Error
	notFound
	accessDenied
	failed
end 'PathResolveError'
```

```maxon
function main() returns ExitCode
	let base = FilePath from "project"
	let source = base.join("src").join("main.maxon")
	let relative = try source.relativeTo(base) otherwise FilePath.empty()
	let parent = try source.parent() otherwise FilePath.empty()
	let web = try FilePath.from("https://example.com/x") otherwise FilePath.empty()
	print("{source.filename()} {source.stem()} {source.fileExtension()} {parent.filename()}\n")
	print("{source.isInside(base)} {source.isRelative()} {relative.join("x").isEmpty()} {web.isEmpty()}\n")
	print("{source.changeExtension(".txt").filename()}\n")
	return 0
end 'main'
```

Output: `main.maxon main .maxon src`, `true true false true`, `main.txt`.

## Directory

Every method takes a [FilePath](#filepath) of any length on Windows, as `File` does.

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Directory.list(path FilePath)` | `FilePathArray` | `DirectoryListError` | The entries of a directory, each joined onto `path`. Throws `notFound` for a directory that does not exist, `accessDenied` for one the process may not list, and `listFailed` for any other failure. |
| `Directory.exists(path FilePath)` | `bool` | — | True when `path` is an existing directory. |
| `Directory.isDirectory(path FilePath)` | `bool` | — | The same as `exists`. |
| `Directory.temporary()` | `FilePath` | `TemporaryDirectoryError` | The directory of temporary files, as Go's `os.TempDir` names it: on Windows what `GetTempPathW` gives, elsewhere `TMPDIR`, or `/tmp` where it is unset or empty. Throws `unnamed` where the system names none. |
| `Directory.createAll(path FilePath)` | — | `DirectoryCreateError` | Create the directory and any missing parents, as Go's `os.MkdirAll` does. A directory that is there already is no error, and neither is one that another creator makes while this call runs. Throws `notADirectory(path)` where an entry that is not a directory is at `path` or at a parent it runs through, and `createFailed(path)` where the system refuses a directory. The root and a relative path of one name have no parent to make. |
| `Directory.createTemporary(pattern String, parent FilePath = FilePath.empty())` | `FilePath` | `TemporaryDirectoryError` | Create a new directory in `parent` and answer its path, as Go's `os.MkdirTemp` does: the name is `pattern` with a part no other directory of `parent` has put at the last `*` of the pattern, or after it where there is none, a part of one width (its process id, clock reading and attempt zero-padded), so every name one pattern makes has one length, and the directory is made by one exclusive call, so two callers never get one. An empty `parent`, the default, is `Directory.temporary()`. Throws `badPattern` for a pattern with a path separator (`/`, and `\` on Windows), and `createFailed` where no directory can be made: a `parent` that is missing or is not a directory, a refusal of the system, or 10000 names all taken. |
| `Directory.delete(path FilePath)` | — | `DirectoryDeleteError` | Remove an empty directory. A directory that still holds an entry throws `notEmpty`. One that another process holds, on Windows as its working directory, throws `busy`. A file or a link at `path`, a dangling link included, throws `deleteFailed`; `notFound` means nothing is at `path`. |
| `Directory.afterRunWait` | `WaitDeadline` | — | A `public static let`: `WaitDeadline.within(2000)`, the bound for removing what a program has just run or been. `Directory.removeTree(path, waitForBusy: Directory.afterRunWait)` asks an entry refused as `busy` again until it goes or 2 seconds have passed, and any other reason an entry stays ends the wait at once, as `waitForBusy` documents below. On Windows a process's image stays busy to a delete for a moment after the process has ended, with no signal of its release, so removing the executable of a child that has just exited needs it; a POSIX host unlinks a file that is held open, so there it seldom does. |
| `Directory.removeTree(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none)` | `FilePathArray` | — | Remove `path` and everything below it, and answer the entries that could not be removed; an empty answer means nothing is left, and a path that does not exist answers empty. A symbolic link or junction is removed as one entry, and what it points at stays as it was. With `waitForBusy` `none`, the removal is one pass. With `within(timeoutMs)` (`WaitDeadline`, see [Subprocess](#subprocess)), an entry refused as `busy` — on Windows, a file a process holds open without sharing its deletion, or a directory that is a process's working directory — is asked again, at once and then after pauses that start at 1 ms and double up to 100 ms, and once the busy entries are gone the directories that stayed only for them are removed. Any other reason an entry stays ends the wait at once. The deadline covers the whole call, and the answer is what stays at return. A POSIX host unlinks a file that is held open, so there the wait seldom applies. |
| `Directory.removeContents(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none)` | `FilePathArray` | — | Remove everything inside the directory `path` and keep the directory, answering what could not be removed and waiting for busy entries as `removeTree` does. |
| `Directory.currentPath()` | `FilePath` | — | The working directory. |

```maxon
enum DirectoryListError implements Error
	notFound
	accessDenied
	listFailed
end 'DirectoryListError'
```

```maxon
enum DirectoryDeleteError implements Error
	notFound
	notEmpty
	deleteFailed
	busy
end 'DirectoryDeleteError'
```

| Error enum | Case | Thrown when |
|------------|------|-------------|
| `DirectoryDeleteError` | `notFound` | Nothing exists at `path` |
| `DirectoryDeleteError` | `notEmpty` | The directory still holds an entry |
| `DirectoryDeleteError` | `deleteFailed` | `path` holds a file or a link (a dangling one included), or the removal fails for any other reason |
| `DirectoryDeleteError` | `busy` | Another process holds the directory: on Windows, its working directory or an open handle that does not share deletion; on Linux and macOS, `EBUSY`, as for a mount point |
| `DirectoryCreateError` | `notADirectory(path)` | An entry that is not a directory is at `path`, or at a parent that `createAll` had to make through |
| `DirectoryCreateError` | `createFailed(path)` | The system refused to make the directory at `path`, and no other creator made it |
| `TemporaryDirectoryError` | `unnamed` | The system names no directory of temporary files |
| `TemporaryDirectoryError` | `badPattern` | The pattern of `createTemporary` holds a path separator |
| `TemporaryDirectoryError` | `createFailed` | `createTemporary` could not make a directory in `parent` |

On every target a path holding a NUL byte is a missing directory: `Directory.createAll` throws `createFailed`, and the
other methods answer as they do for a directory that is not there.

```maxon
function main() returns ExitCode
	let dir = FilePath from "listing-demo"
	try Directory.createAll(dir.join("nested")) otherwise panic("cannot make the directory")
	print("{Directory.exists(dir)}\n")
	try File.writeText(dir.join("a.txt"), content: "a") otherwise panic("write")
	for entry in try Directory.list(dir) otherwise panic("list") 'each'
		print("{entry.filename()} {Directory.isDirectory(entry)}\n")
	end 'each'
	print("{Directory.currentPath().isAbsolute()}\n")
	return 0
end 'main'
```

It prints `true`, then `a.txt false` and `nested true` in the order the OS lists them, then `true`.
`Directory.list` does not report `.` or `..`.

## Console

`Console.stdin()` returns a [StreamReader](#stream) over standard input, a `StdinReader`. Keep one reader for
the life of the program: a new reader does not see input an earlier one already buffered.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Console.stdin()` | `StdinReader` | — | A reader over standard input with nothing buffered. Its source is a `StdinSource`, whose `readSome(most ReadCapacity)` reads up to `most` bytes of standard input, an empty array at its end. |
| `Console.stdoutWantsColor()` | `bool` | — | True when standard output is a terminal, `NO_COLOR` is unset and `TERM` is other than `dumb` (compared case-insensitively): output may then carry ANSI escapes. `NO_COLOR` set to any value turns colour off; Windows reads an empty value as unset. `false` on `wasm32-wasi`. |

`readLine()` answers `LineOrEnd.line(text)` without the `\n` or a `\r` before it, a last line with no
terminator included, and `ended` once input has ended; `readBytes(n)` answers up to `n` bytes, unchanged, from
the same buffer.

```maxon
function echoLine(mutates stdin StdinReader) returns bool
	let read = try stdin.readLine() otherwise return false
	match read 'read'
		line(text) then print("[{text}]\n")
		ended then return false
	end 'read'
	return true
end 'echoLine'

function main() returns ExitCode
	var stdin = Console.stdin()
	var lines = 0 as Count
	while echoLine(stdin) 'read'
		lines = try lines + 1 otherwise 0
	end 'read'
	print("{lines} lines\n")
	return 0
end 'main'
```

Given `one\r\ntwo\nthree` on stdin, it prints `[one]`, `[two]`, `[three]`, `3 lines`.

## Stream

`StreamReader` is one buffered reader over any byte source: a child process's output stream, a file, a
`TcpClient`, a `TlsStream` or standard input. It holds its source in the public field `source`, for the
source's own operations (`send` on a `TcpClient`, `close()` on a `FileSource`), and the bytes read from it but
not yet handed out.

```maxon fragment
interface ByteSource
	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
end 'ByteSource'

type StreamReader uses Source where Source implements ByteSource
```

A source's `readSome` answers between one and `most` bytes, parking the calling green thread until one
arrives, and an empty array only at the end of the stream.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `StreamReader.over(source Source)` | `StreamReader` | — | A reader over `source` with nothing buffered. |
| `readLine()` | `LineOrEnd` | `StreamError` | `line(text)` without its LF or a CR before it, however long, a last line with no LF included; `ended` at the end of the stream. |
| `readLineWithin(cap LineCap)` | `LineRead` | `StreamError` | `line(text)` and `ended` as `readLine`; `pastTheCap` when no LF arrives within `cap` bytes. |
| `readUntil(delimiter String, cap LineCap)` | `LineRead` | `StreamError` | The text up to `delimiter`, nothing stripped; the delimiter is consumed. `ended` when the stream ends before a delimiter, and `pastTheCap` as `readLineWithin`. |
| `readBytes(count BytePos)` | `ByteArray` | `StreamError` | Exactly `count` bytes, fewer only at the end of the stream. |
| `readToEnd()` | `ByteArray` | `StreamError` | Every byte left. |
| `unreadBytes()` | `BytePos` | — | The bytes read from the source and not yet handed out. |
| `readContentLengthFrame()` | `String` | `FrameError` | One message framed by `Content-Length` headers, as the Language Server Protocol and the Debug Adapter Protocol frame theirs: its header block (field lines up to an empty line), then exactly as many bytes of body as the header announces, which the call returns as text. See below. |

`pastTheCap` consumes nothing: the bytes stay buffered and the next read sees them. `StreamMessageCap`, 64 MiB,
is the cap for a line that carries a whole protocol message.

```maxon
union LineOrEnd
	line(text String)
	ended
end 'LineOrEnd'

union LineRead
	line(text String)
	ended
	pastTheCap
end 'LineRead'

union StreamError implements Error
	timedOut
	closed
	failed(reason String)
	secure(error TlsError)
end 'StreamError'
```

| Case | Meaning |
|------|---------|
| `timedOut` | A read deadline set on the source passed |
| `closed` | The source was closed: a `TlsStream` after `close()`, or a child released while its reader was out |
| `failed(reason)` | The read failed, for `reason` |
| `secure(error)` | The TLS session failed, its handshake included, with its `TlsError`: `truncated` for a connection that ended without a close_notify |

`displayReason()` renders any case as one line.

**Content-Length framing.** `readContentLengthFrame()` reads header lines, each of at most 8192 bytes and the block of at most
64 KiB, until the empty line. A header name is read without regard to case; the `Content-Length` field's value is a run of decimal
digits between any spaces and tabs, no larger than `StreamMessageCap`, and a message that repeats the field is well formed only
if every copy gives the same count. Any other header is ignored. The body is the next `Content-Length` bytes. The functions
below write the same framing.

| Function | Returns | Description |
|----------|---------|-------------|
| `contentLengthFrame(body String)` | `String` | `Content-Length: <the byte length of body>`, a CR LF, an empty line, and `body`. |
| `writeContentLengthFrame(body String)` | — | Writes `contentLengthFrame(body)` to standard output. |
| `writeLineFrame(body String)` | — | Writes `body` and a line feed to standard output in one write: the framing of a protocol that sends one message per line, as the Model Context Protocol does on standard input and output. Panics when `body` holds a line feed. |

`readContentLengthFrame()` throws a `FrameError`:

```maxon fragment
union FrameError implements Error
	ended
	malformed(detail String)
end 'FrameError'
```

| Case | Meaning |
|------|---------|
| `ended` | The stream ended before the message's headers did |
| `malformed(detail)` | The header block ran past its limits, a field line is not `name: value` or is folded, there is no `Content-Length`, its value is not a byte count or is past `StreamMessageCap`, two copies of it differ, a read failed, or the stream ended before the body did; `detail` says which |

`displayReason()` renders either case as one line.

| Source | Reader | From |
|--------|--------|------|
| `ChildOutput` | `ChildOutputReader` | `StreamingSubprocess.takeStdout()`, `takeStderr()` ([StreamingSubprocess](#streamingsubprocess)) |
| `FileSource` | `FileStreamReader` | `File.openRead(path)` ([File](#file)) |
| `TcpClient` | `TcpStreamReader` | `StreamReader.over(client)` ([TcpClient](/docs/stdlib/network/#tcpclient)) |
| `TlsStream` | `TlsStreamReader` | `StreamReader.over(stream)` ([TlsStream](/docs/stdlib/network/#tlsstream)) |
| `StdinSource` | `StdinReader` | `Console.stdin()` ([Console](#console)) |

Each source's `readSome(most ReadCapacity)` is public. `FileSource.close()` closes its file. A `TcpClient` and
a `TlsStream` are noncopyable, so `StreamReader.over` moves one into the reader, and the program sends through
`reader.source`.

```maxon
function main() returns ExitCode
	let path = FilePath from "notes.txt"
	try File.writeText(path, content: "one\r\ntwo\n") otherwise return 1
	var reader = try File.openRead(path) otherwise return 2
	let first = try reader.readLine() otherwise panic("read failed")
	let rest = try reader.readToEnd() otherwise panic("read failed")
	try reader.source.close() otherwise return 3
	let line = match first 'first'
		line(text) gives text.clone()
		ended gives ""
	end 'first'
	print("{line} {String.from(rest)}")
	try File.delete(path) otherwise return 4
	return 0
end 'main'
```

It prints `one two` and a newline.

## CommandLine

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `CommandLine.args()` | `StringArray` | — | Every argument, the program path first. A fresh array each call. |
| `CommandLine.optionValue(arg String)` | `String` | `StringError.notFound` | Everything after the first `=` of `--key=value`, later `=` included. |
| `CommandLine.getOptionValue(name String)` | `String` | `StringError.notFound` | The value of the first `--name=value` argument. |
| `CommandLine.readOptionalIntArgument(position Count, otherwise Count)` | `Count` | `ParseError.invalidFormat` | The non-negative integer in the argument at `position` (0 is the program path, 1 the first argument after it), or `otherwise` when there is no argument at `position`. An argument present but not a non-negative integer, or beyond `i64.max`, throws. |

```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let mode = try CommandLine.getOptionValue("mode") otherwise "default"
	let note = try CommandLine.optionValue("--note=a=b") otherwise ""
	print("{args.count()} {mode} {note}\n")
	return 0
end 'main'
```

Run as `program --mode=fast`, it prints `2 fast a=b`.

```maxon
function main() returns ExitCode
	let rounds = try CommandLine.readOptionalIntArgument(1, otherwise: 1000) otherwise return 2
	print("{rounds} rounds\n")
	return 0
end 'main'
```

Run as `program 50` it prints `50 rounds`, run bare it prints `1000 rounds`, and run as `program -3` or `program many` it returns 2.

## Log

The log library makes no program-wide default: a program makes a `Logger` (or a `LogRoot` that makes them) and passes it to
the functions that log. A record is a level, a message and typed attributes, and it is written, whole, before the call
returns. The arguments of a call are lazy (see Lazy parameters in [LANGUAGE_REFERENCE.md](/docs/language/overview/)), so a call
the logger refuses is one compare and a branch, and evaluates neither the message nor the attributes.

```maxon
function load(log Logger, rows Count)
	log.debug("parsed {rows} rows")
	log.info("loaded", attrs: [LogAttr.count("rows", value: rows)])
end 'load'

function main() returns ExitCode
	let log = Logger.console(level: LogLevel.info, format: LogLineFormat.json, options: LogOptions.create(addTime: false))
	log.info("started", attrs: [LogAttr.string("mode", value: "fast"), LogAttr.count("workers", value: 4)])
	load(log, rows: 12)
	let requests = log.withAttrs([LogAttr.string("service", value: "api")]).withGroup("req")
	requests.error("failed", attrs: [LogAttr.bool("retry", value: false)])
	return 0
end 'main'
```

Output:

```
{"level":"INFO","msg":"started","mode":"fast","workers":4}
{"level":"INFO","msg":"loaded","rows":12}
{"level":"ERROR","msg":"failed","service":"api","req":{"retry":false}}
```

The text format writes `time=… level=… source=file:line msg=…` and then ` key=value` for each attribute; a value that is
empty or holds a space, a control byte, a quote, `=` or the delete byte is quoted with `Json.quote`'s escapes. The JSON format
writes one object per line, and a float that JSON cannot hold as a string.

### Writing records

Each writer takes `lazy message String`, then `lazy attrs LogAttrs` (default empty), then `file String` and
`line SourceLineNumber`, which default to the caller's location and feed the `source` output.

| Member | Returns | Description |
|--------|---------|-------------|
| `Logger.console(level, stream, format, options)` | `Logger` | A logger that writes to a standard stream. The defaults are `LogLevel.info`, `LogStream.standardOutput`, `LogLineFormat.text` and `LogOptions.standard()`. |
| `Logger.file(path FilePath, level, format, options)` | `Logger` | A logger that appends to a file, made where it is not there. Throws `FileWriteError` where the open fails. The file stays open for the life of the process, one descriptor and one lock for every logger of it. |
| `trace`, `debug`, `info`, `warn`, `error` | — | Log `message` at that level. |
| `log(level LogLevel, message, attrs, file, line)` | — | Log at any level, a custom one included. |
| `enabled(level LogLevel)` | `bool` | True when this logger writes `level`: a guard for work that only a record needs. |
| `droppedRecords()` | `Count` | How many records the sinks of this logger dropped. |

A lazy argument holds no `try`, `await` or closure (E3984) and moves nothing of the caller's (E3983), so a `String` put in an
attribute is copied: `LogAttr.string("path", value: path.clone())`. Bind a value that needs a `try` before the call, or
guard the work with `if log.enabled(LogLevel.debug)`. A function with a lazy parameter meets no requirement (E3988), so a
program passes the `Logger` itself and does not put it behind an interface of its own.

### Levels

A `LogLevel` is a rank; a record is written when its rank is at or above the logger's floor.

| Member | Returns | Description |
|--------|---------|-------------|
| `LogLevel.trace`, `.debug`, `.info`, `.warn`, `.error` | `LogLevel` | Ranks -8, -4, 0, 4 and 8. |
| `LogLevel.create(rank LogRank)` | `LogLevel` | A custom level, named relative to a standard level near it: rank 2 prints `INFO+2`, rank -6 `DEBUG-2`, rank 12 `ERROR+4`. |
| `LogLevel.named(name String, rank LogRank)` | `LogLevel` | A custom level that prints `name`. |
| `rank` | `LogRank` | The rank. |
| `name()` | `String` | The printed name. |

`LogLevels` is the immutable value of a sink's floor with its overrides by level group: `LogLevels.minimum(level)`, then
`level()`, `groupLevel(group)`, `enables(level)`, and the copies `withLevel(level)`, `withGroupLevel(group, level:)` and
`withoutGroupLevel(group)`. The most specific group wins: an override for `db.pool`, else `db`, else the minimum.

### Attributes

| Member | Returns | Description |
|--------|---------|-------------|
| `LogAttr.string(key String, value String)` | `LogAttr` | A text attribute. |
| `LogAttr.count(key String, value Count)` | `LogAttr` | A count attribute. |
| `LogAttr.int(key String, value LogInteger)` | `LogAttr` | An integer attribute. |
| `LogAttr.float(key String, value LogReal)` | `LogAttr` | A float attribute, printed in its shortest round-trip form. |
| `LogAttr.bool(key String, value bool)` | `LogAttr` | A boolean attribute. |
| `LogAttr.group(name String, attrs LogAttrs)` | `LogAttr` | `attrs` nested under `name`: `req.method` in text, `"req":{"method":…}` in JSON. |

`LogAttrs` is `Array with LogAttr`, written as an array literal at the call. There is no `LogField`, `LogValue` or frozen
record.

### Loggers

A `Logger` carries its own copy of its floor, and attributes and a group to every record it writes.

| Member | Returns | Description |
|--------|---------|-------------|
| `withAttrs(attrs LogAttrs)` | `Logger` | A logger that adds `attrs` before each record's own, under the logger's current group. |
| `withGroup(name String)` | `Logger` | A logger whose later attributes are nested under `name`. It nests attributes only; level groups are the root's. |
| `level()` | `LogLevel` | The floor. |
| `setLevel(level LogLevel)` | — | Change this logger's floor, never below its group's least, so an admitted call always has a sink. |
| `withLevel(level LogLevel)` | `Logger` | A copy of this logger with another floor. |

### A root and its sinks

A `LogRoot` is a linear owner of named sinks, each with its own levels. It makes the loggers, changes the levels, and its `end`
closes the files it opened and gives each custom writer back to its `finish`.

```maxon
function main() returns ExitCode
	var root = LogRoot.create()
	try root.addConsole("out", level: LogLevel.debug, format: LogFormat.text(LogOptions.create(addTime: false))) otherwise panic("sink")
	try root.setGroupLevel("out", group: "db", level: LogLevel.warn) otherwise panic("sink")
	let app = root.logger()
	let db = root.logger(group: "db")
	app.debug("started")
	db.info("filtered")
	db.warn("slow", attrs: [LogAttr.float("seconds", value: 1.5)])
	let ended = try root.end() otherwise 0
	print("{ended}\n")
	return 0
end 'main'
```

Output:

```
level=DEBUG msg=started
level=WARN msg=slow seconds=1.5
0
```

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `LogRoot.create()` | `LogRoot` | — | A root with no sink. |
| `addConsole(name, stream, level, format)` | — | `LogError` | A sink that writes to a standard stream. |
| `addFile(name, path FilePath, level, format)` | — | `LogError` | A sink that appends to a file; `openFailed` when it cannot open. |
| `addWriter(name, consumes writer LogWriter, level, format)` | — | `LogError` | A sink over a writer of the program's own. |
| `logger(group String = "")` | `Logger` | — | A logger of a level group, whose floor is the least of its sinks' floors for the group. |
| `setLevel(sink, level)` | — | `LogError` | Change a sink's floor. |
| `setGroupLevel(sink, group, level)` | — | `LogError` | Give a level group its own floor on a sink. |
| `clearGroupLevel(sink, group)` | — | `LogError` | Return a group to the sink's floor. |
| `subscribe(listener LogLevelListener.handle)` | — | — | Send each later level change to a service. |
| `dropped(sink)` | `Count` | `LogError` | What a sink dropped: a failed write, or a write after `end`. |
| `end(destructs self)` | `Count` | `LogEndError` | Ends the root and gives how many sinks it ended. The console sinks are not ended, since the streams are the process's. Every sink is ended even where one fails, and the first failure is `closeFailed(sink)`. |

`LogError` has the cases `noSuchSink(name)`, `duplicateSink(name)` and `openFailed(name, cause)`. `LogFormat` is
`text(options)`, `json(options)` or `custom(formatter)`; `LogOptions.create(addTime, addSource)` says whether a line carries its
time (RFC 3339, UTC, to the millisecond in text and the nanosecond in JSON) and its `file:line`, and `LogOptions.standard()` is
the time on and the source off. `LogLineFormat` has the cases `text` and `json`, and `LogStream` the cases `standardOutput` and
`standardError`. `Logger.console` writes to standard output by default.

### Changing levels at run time

No word is shared between threads: each logger carries its own copy of its floor, and a change reaches it by a new logger or
by a message. A root's change makes a new frozen `LogLevelTable` and sends it to each service that subscribed. A service
implements `LogLevelListener` with `setLogLevels(mutates self, levels frozen with LogLevelTable)`, which hands the table to its
logger's `applyLevels`; declare that message `@policy Latest`, so only the newest table is handled. A service that has stopped
is dropped at the first send it fails. A service that did not subscribe, or code that holds a logger and is given no new one,
keeps the floor it had.

### Formats and writers of your own

`LogFormatter` (`format(record, into:)` and `formatBound(attrs, group:, into:)`) and `LogWriter` (`write(mutates self, bytes
ByteArray)` and `finish(consumes self)`) require `service`, since they run on whatever thread logs. A writer is moved into its
sink and called under the sink's lock, one record whole at a time, so it keeps its state with no lock of its own. It must be
droppable to be an interface value, so an open file is no writer: `addFile` is the file sink. A custom formatter is lent a
`LogRecord` with `time`, `level`, `message`, `attrs`, `bound` (the bytes of the logger's bound attributes as the formatter wrote
them), `group`, `file` and `line`.

## Process

`Process` describes the running program. To start other programs see [Subprocess](#subprocess).

### ExitCode

`ExitCode` is the return type of `main`: `int(0 to u32.max)` on Windows and `int(0 to 255)` on Linux, macOS
and WASI, matching what each platform can report.

### Members

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.executablePath()` | `FilePath` | `ProcessIntrospectionError.pathUnavailable` | Absolute path of the running executable. |
| `Process.id()` | `Pid` | — | This process's id. |
| `Process.namespace()` | `String` | — | The pid space this process belongs to: on Linux the machine's identity (`/etc/machine-id`, else `/var/lib/dbus/machine-id`, else the kernel's boot id, the one part a reboot changes), `/` and the `/proc/self/ns/pid` link target; the boot session's UUID (`kern.bootsessionuuid`) on macOS; the machine's `MachineGuid` on Windows. Two processes may probe each other's ids when their namespaces are equal: both draw ids from one space on one machine, and on Linux and Windows, where a reboot keeps the name, an id may name a later process that reused it, after a reboot as within one boot. `""` when the host withholds it: the process may then judge no id it read from elsewhere. |
| `Process.isAlive(pid Pid)` | `bool` | — | True while the process with id `pid` is running; `false` once its exit has begun or it has ended, whether or not its parent has reaped it, and for an id no host hands out (0, or one past 32 bits). |
| `Process.endDescendants()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.survived(pid)` | End every process descended from this one that is still running, detached ones included, wait until each has ended, and answer them; a descendant that has already ended is left out, and so is a Linux run's reaper: that of a run of this program is left, and any other is ended with the rest. On Windows the system's console host (`conhost.exe`) of a descendant's console is ended with it and not answered: no process started it. On macOS, which keeps no record of a process's descendants past its parent's end, a descendant is a live member of a process group this process holds (each child it starts leads a group of its own, held while the child is unreaped or an anchor of this process is in the group, [MxSubprocessError](#mxsubprocesserror)), so a process this one started is found, and so is what a child starts in its group whatever became of its parent; a process that leaves its group (a detach, or the child of another Maxon program's run, which leads a group of its own) is found while this process is its parent, and not once its parent has ended. Throws `unlisted` when the host cannot list every descendant, and `survived` with the id of the first that has not ended five seconds after its kill; either way it has ended every other descendant it found. Panics when the answer needs more than 64 KiB, which it reports after ending them all. An end takes its last look only when no start of this process is on its way, so the child of a start that has begun is ended too. `maxon test` and `spec-test` call it at the end of each test and case (see [Processes a test leaves](/docs/cli/#commands)). A program that calls it tracks its descendants from startup, so the first call also finds the processes started before it. |
| `Process.endDescendantsForExit()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.survived(pid)` | The end of the descendants that a process makes as it is about to exit, which answers and throws as `Process.endDescendants()` does: it first closes the process to new starts, so that every start after it waits until the process exits and never begins, then waits until no start is on its way, so that every child already started is found, and ends them all within the one bound of five seconds. A `maxon` command given `--exit-on-stdin-eof` makes it when its standard input ends (see [CLI_REFERENCE](/docs/cli/#commands)). |
| `Process.setPriority(level ProcessPriority)` | — | `ProcessPriorityError.notPermitted`, `.refused`, `.unsettled`, `.unexplained` | Set this process's scheduling priority, for every thread it has and the threads and processes it starts afterwards, to `idle`, `background`, `normal` or `high`: on Windows the priority classes IDLE, BELOW_NORMAL, NORMAL and ABOVE_NORMAL, on Linux and macOS the nice values 19, 10, 0 and -10. A level above the process's own needs privilege on Linux and macOS (`notPermitted`), `refused` is any other refusal, and `unsettled` is Linux's where threads kept starting while each was set, and `unexplained` an answer of the runtime that is none of these; nothing is substituted for a refused level. Not run by the interpreter. |
| `Process.priority()` | `PriorityReading` | — | This process's scheduling priority: `level(priority)` where the host's value is one of the levels, or `other(raw)` with the host's raw value (a priority class, or a nice value). Not run by the interpreter. |
| `Process.environmentVariable(name String)` | `String` | `ProcessIntrospectionError.variableUnset`, `.environmentUnreadable` | The variable's value. Names are case-insensitive on Windows (`Path` answers to `PATH`) and exact elsewhere. A name that holds a NUL names no variable, and on Linux and macOS neither does one that holds an `=`, which no entry's name does: either throws as an unset variable does. An unset variable throws; a variable set to `""` returns `""`. |
| `Process.setEnvironmentVariable(name String, value String)` | — | `ProcessEnvironmentError.invalidName`, `.invalidValue`, `.changeFailed` | Set a variable of this process's own environment, as Go's `os.Setenv` does: every later `environmentVariable` and `currentEnvironmentEntries` gives the value, and so does every child started with `Environment.inherit` or `inheritUpdating`. A variable set before is replaced in place, a new one is added last. A name that is empty or holds `=` or a NUL is `invalidName`, a value with a NUL `invalidValue`; `changeFailed` is the host's refusal (Windows, for a value past 32,767 characters). Safe beside readers on other threads. Not run by the interpreter. |
| `Process.removeEnvironmentVariable(name String)` | — | `ProcessEnvironmentError.invalidName`, `.changeFailed` | Remove a variable from this process's own environment, as Go's `os.Unsetenv` does; every later read, and every child that inherits the environment, finds it unset. Removing a variable that is not set changes nothing and does not throw. Not run by the interpreter. |
| `Process.currentEnvironmentEntries()` | `StringArray` | `ProcessIntrospectionError.environmentUnreadable` | Every `NAME=VALUE` entry, in the order the OS reports them. Throws when the OS fails to hand the environment over. |
| `Process.envEntryName(entry String)` | `String` | — | The text before the first `=` (searching from the second byte, so Windows' `=C:=C:\dir` entries keep their name). |
| `Process.envEntryValue(entry String)` | `String` | — | The text after that `=`, or `""`. |
| `Process.envNameKey(name String)` | `String` | — | The key a variable name is compared by: lower-cased on Windows, `name` as given elsewhere. Two names with equal keys are one variable. |
| `EnvNameValueSeparator` | `Byte` | — | The separator byte, `=` (61). |

```maxon
enum ProcessIntrospectionError implements Error
	pathUnavailable
	variableUnset
	environmentUnreadable
end 'ProcessIntrospectionError'
```

```maxon
enum ProcessEnvironmentError implements Error
	invalidName
	invalidValue
	changeFailed
end 'ProcessEnvironmentError'
```

```maxon
function main() returns ExitCode
	let exe = try Process.executablePath() otherwise FilePath.empty()
	let unset = try Process.environmentVariable("SURELY_NOT_SET_ANYWHERE") otherwise "unset"
	print("{exe.isAbsolute()} {unset}\n")
	print("{Process.envEntryName("A=b=c")} {Process.envEntryValue("A=b=c")}\n")
	return 0
end 'main'
```

Output: `true unset` and `A b=c`.

`DescendantProcess` is one process `Process.endDescendants()` ended: `pid` (`Pid`) and `name` (`String`),
the name the host gives its executable with every byte outside printable ASCII shown as `?`.
`DescendantProcess.create(pid, name:)` makes one. `DescendantProcessArray` is `Array with DescendantProcess`.

```maxon
union DescendantsEndError implements Error
	unlisted
	survived(pid Pid)
end 'DescendantsEndError'
```

## Subprocess

`MxSubprocess` starts child processes. `MxSubprocess.run` waits for the child and collects its output;
`Configuration` gives full control; `StreamingSubprocess` keeps the child's pipes open for line-by-line
conversation. A spawn from a green thread parks that green thread, so others keep running.

The library's four types of this page carry the prefix `Mx` (`MxSubprocess`, `MxWaitDeadline`, `MxCollectedOutput` and
`MxSubprocessError`), because the compiler builds in types of its own named `Subprocess`, `WaitDeadline`, `CollectedOutput` and
`SubprocessError`, which take no `Configuration`, `workingDirectory:` or `deadline:`. A program that runs a child names the `Mx`
types, except where a call takes a built-in: `Directory.removeTree` and `Directory.removeContents` take the built-in
`WaitDeadline`. [Executable](#executable) is the library's alone, and the built-in `Subprocess.run`, `runWithDeadline` and
`runInDirectory` take it too.

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let result = try MxSubprocess.run(Executable.name("git"), arguments: args) otherwise (e) 'failed'
		print("could not run git: {e.displayReason()}\n")
		return 1
	end 'failed'
	print("{result.succeeded()} {result.exitCode()} {result.stdout.startsWith("git version")}\n")
	return 0
end 'main'
```

With `git` on `PATH`, it prints `true 0 true`.

### MxSubprocess

`dumpGrace` asks a Maxon program for the dump of its runtime's state before the deadline ends it: with `within(ms)`, the
deadline first sends the child SIGQUIT on Linux and macOS (to the child alone, not its group) or sets its event
`Local\maxon-dump-<pid>` on Windows ([CLI reference](/docs/cli/), exit codes), waits up to `ms` for it to exit, and
then ends the tree as it would; the collected standard error holds the dump, and the run is still a `timeout`. A child that has
exited by the deadline, and on Windows one that runs no Maxon scheduler, is not asked and gets no wait. `none` asks for no dump.
A child that has a `launcherRoute` is asked through it instead: the route's command runs with the verb `dump`, and the wait begins
once it has exited, so the dump of a Linux program that runs under WSL, where the child is `wsl.exe`, is asked of the program itself.

| Method | Returns | Description |
|--------|---------|-------------|
| `MxSubprocess.run(executable Executable, arguments StringArray, workingDirectory WorkingDirectory = WorkingDirectory.inherit, deadline MxWaitDeadline = MxWaitDeadline.none)` | `MxCollectedOutput` | Inherit the environment, no stdin, collect stdout and stderr up to 16 MiB each, and wait for the child as `deadline` allows ([MxWaitDeadline](#mxwaitdeadline)). |
| `MxSubprocess.runConfiguration(config Configuration)` | `MxCollectedOutput` | Run a configuration; `config.run()` calls this. |
| `MxSubprocess.runDetachedConfiguration(config Configuration)` | `Pid` | Start detached; `config.runDetached()` calls this. |

All of them throw `MxSubprocessError`. A run that fails on macOS after its child ran, where its end of the child's tree
did not finish, throws `treeNotEnded` with the cause `TreeEndCause.start` ([MxSubprocessError](#mxsubprocesserror)).

### MxWaitDeadline

```maxon
union MxWaitDeadline
	none
	within(timeoutMs WaitDeadlineMs)
end 'MxWaitDeadline'
```

How long a run or a `StreamingSubprocess.wait` waits for the child: `none` until it exits, `within(timeoutMs)`
at most `timeoutMs` milliseconds, which is at least one (`WaitDeadlineMs` is `int(1 to u64.max)`). A deadline
that passes kills the child's whole process tree and throws `timeout`, or `treeNotEnded` when that tree cannot
be fully ended ([MxSubprocessError](#mxsubprocesserror)). `Directory.removeTree` and `Directory.removeContents` take
one as `waitForBusy`, the time they wait for an entry another process holds ([Directory](#directory)).

### Executable

```maxon
union Executable
	name(value String)
	path(value FilePath)
end 'Executable'
```

`name` is searched for when the child is spawned; `path` is used as given. A relative `path` is relative
to the child's `workingDirectory` on every OS, and to the parent's working directory under `WorkingDirectory.inherit`. A
`name` that carries a directory part (`sub/tool`, `./tool`, or on Windows `C:tool`) is anchored the same
way and looked for in that one directory.

On POSIX a `name` is searched for on `PATH` alone. On Windows the search follows `CreateProcessW`'s
order: the directory the running program was loaded from, this program's working directory while
`NoDefaultCurrentDirectoryInExePath` is unset, the system directory, the 16-bit system directory, the
Windows directory, then `PATH`. On Windows a name with an extension is tried as given, and a name without
one is tried with each `PATHEXT` extension in turn.

| Member | Returns | Description |
|--------|---------|-------------|
| `resolve()` | `FilePath` | The arm as a path, without searching `PATH`. Throws `ExecutableError.notFound` only for a name that is not a valid path; it is not an "is this installed" check. |
| `displayName()` | `String` | A readable form for messages. |

`ExecutableError` has one case, `notFound`.

### Wsl

`Wsl` builds what a Windows program starts to run a Linux program in WSL's default distribution: `wsl.exe --exec /bin/sh -c
"exec <words>"`. The whole command line is one argument and each word in it is single-quoted for the shell, because `wsl.exe`
refuses an empty argument. `exec` leaves no shell in the process tree. The Linux program gets the variables that `WSLENV`
names, and starts in the Windows working directory as WSL translates it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Wsl.executable()` | `Executable` | `wsl.exe`, by name. |
| `Wsl.maxonRun(program, arguments:, token:, endsTreeAtExit:)` | `WslRun` | The run of the Maxon program built for x64 Linux at `program`, a Windows path with a drive, with `arguments`: its `arguments`, those of `wsl.exe`, and its `route`, the `LauncherRoute` that reaches the program's Linux tree (`WslRun`). The program starts as its runtime's launcher (`runtime/README.md`, `linux_reaper.maxon`), which starts it again as the program and ends as it ends. WSL's `Relay` can lose the last output of a process it reaps among the orphans it adopted; under the launcher, `Relay` has only the launcher as its child, and every orphan of the program's tree belongs to the launcher. The Linux processes are outside the tree of the Windows run of `wsl.exe`, so the launcher ends them: with `endsTreeAtExit`, once the program has ended, the launcher ends every process of the program's tree still running and writes a line of each at the end of the program's standard error, framed with `token`, which `Wsl.leftRunning` takes out. `token` names the launch, in the launcher's arguments, so that the route finds the launcher of one run: a `Configuration` takes the route as its `launcherRoute`, a `StreamingSubprocess` with `setLauncherRoute` and `runChildFedAfterLine` as `launcherRoute`, and the run's deadline, its `RunEnd` and `endTree()` then run a second `wsl.exe` command with the verb `dump` or `end`: the program is sent SIGQUIT (its dump, within `dumpGrace`), or the whole tree below the launcher is ended and the command exits once it is, 0 when every process has ended, so that `endTree()` is `ended` or `survived` for the Linux tree. WSL's hangup to the launcher once `wsl.exe` has ended ends the tree only for a run that dies. Throws `WslError.noDrive` for a path with no drive. |
| `Wsl.leftRunning(stderr, token:)` | `WslLeftRunning` | The standard error of a program that `maxonRun` ran with `endsTreeAtExit: true` and `token`, split: `stderr` is every byte the program wrote, and `left` (a `DescendantProcessArray`) each process the launcher ended, its id and its name. A frame is the end of a line, from its last `@@maxon-spec@@!` to a tab and the token, and may follow output the program wrote on that line; a frame with another token, or none, is the program's own output and stays. |
| `Wsl.distributionProgram(program, arguments:)` | `StringArray` | The arguments that run one of the distribution's own programs (`/bin/sh`, `cat`), found as its shell finds it, with `arguments`. Only a Maxon program can be its own launcher, so this program is `Relay`'s child, and its last output can be lost when an orphan of its tree ends at the same time. |
| `Wsl.readiness()` | `WslReadiness` | Whether this host runs Linux programs through WSL: it starts `/bin/true` in the default distribution, waits up to 60 s for it to exit, ends the probe's process tree (`wsl.exe` leaves `wslhost.exe` running in it) and judges the exit code with `readinessOf`. `unstarted(error)` when `wsl.exe` does not start or does not exit within the wait. |
| `Wsl.readinessOf(exitCode)` | `WslReadiness` | What a probe's exit code says: `ready` for 0, and `noDistribution(exitCode)` for any other, as `wsl.exe` exits on a host with no distribution installed. |
| `WslReadiness.problem()` | `Option with String` | Why WSL runs no program, with the fix (`wsl --install`, or `wsl --install -d Ubuntu` and starting it once), or none for `ready`. |
| `Wsl.path(windowsPath)` | `String` | The path in WSL of a Windows path with a drive: `C:\dir\file` becomes `/mnt/c/dir/file`, with the drive letter in lower case and each `\` a `/`. Throws `WslError.noDrive` when the path does not start with a drive letter and a colon. |

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let run = try Wsl.maxonRun("C:\\out\\app", arguments: args, token: "app-run", endsTreeAtExit: false) otherwise return 1
	var config = Configuration.create(Wsl.executable())
	config.arguments = run.arguments.clone()
	config.launcherRoute = Option.some(run.route.clone())
	let result = try config.run() otherwise return 1
	return match result.status 'status'
		exited(code) gives code as ExitCode
		signalled(signal) gives 1
	end 'status'
end 'main'
```

### WorkingDirectory

```maxon
union WorkingDirectory
	inherit
	at(path FilePath)
end 'WorkingDirectory'
```

Where the child starts. `inherit` is the parent's working directory; `at(path)` is `path`, and a relative
`path` is relative to the parent's working directory. `at` with the empty path fails the spawn with
`SubprocessError.spawnFailed`, whose reason names `WorkingDirectory.inherit`. On Windows a child's working directory is held
to 260 characters, even where long paths are enabled; a start in an existing directory of that length or more throws
`spawnFailed` whose reason is `os error 267` followed by that limit and the fix, to start the child from a shorter directory.
A program's own path has no such limit.

### Configuration

Create one with `Configuration.create(executable)` (or `Configuration.create(executable, workingDirectory: WorkingDirectory.at(dir))`),
assign the fields you need, then run it.

| Field | Type | Default |
|-------|------|---------|
| `executable` | `Executable` | as given |
| `arguments` | `StringArray` | empty |
| `workingDirectory` | [`WorkingDirectory`](#workingdirectory) | `inherit` |
| `environment` | `Environment` | `inherit` |
| `standardInput` | `InputSource` | `none` |
| `standardOutput` | `OutputDestination` | `collect` up to 16 MiB |
| `standardError` | `OutputDestination` | `collect` up to 16 MiB |
| `deadline` | [`MxWaitDeadline`](#mxwaitdeadline) | `none` |
| `dumpGrace` | [`MxWaitDeadline`](#mxwaitdeadline) | `none` |
| `launcherRoute` | `Option with` `LauncherRoute` | `none` |
| `runEnd` | `Option with` [`RunEnd`](#runend)`.handle` | `none` |
| `endsTreeAtExit` | `bool` | `false` |
| `platformOptions` | `PlatformOptions` | `PlatformOptions.defaults()` |

| Method | Returns | Description |
|--------|---------|-------------|
| `run()` | `MxCollectedOutput` | Run and collect. Throws `MxSubprocessError`. |
| `runDetached()` | `Pid` | Start without waiting and return the process id. Standard streams are discarded. The process leads a tree of its own: a session on Linux and macOS, and on Windows a job object named `Local\maxon-tree-<pid>`, which it holds open until it ends. It and every process it starts are outside the tree of every child this program starts, and of any `killTree()`, and it outlives this program. It belongs to none of this program's runs, so no deadline or `endTree()` of theirs ends it. Where this program is itself of the tree of another program's run, the detach belongs to that tree on Windows and Linux and ends with that run's deadline or `endTree()` ([MxSubprocessError](#mxsubprocesserror)): on Windows through the run's job, and on Linux through the run's reaper even when the detach's parent has exited. On macOS a run's tree is the process groups the run holds, and the detach, which leads a session of its own, is outside it: that run's end leaves it running. Throws `MxSubprocessError`: `detachRefused` on Windows when the job this program runs in does not allow breakaway, and `spawnFailed` on Linux when the child cannot start its own session. |

`PlatformOptions` has two `bool` fields, `windowsHideWindow` and `windowsCreateNewProcessGroup`;
`PlatformOptions.defaults()` sets both false. On Windows a child shares this program's console, and Ctrl+C at it reaches the
child; `windowsHideWindow` gives the child a console of its own, which has no window to show, even when this program has one.
A child of a program that has no console (a service, a GUI program, an agent's tool) and a detached child always get such a
console, so no child, and no console program it starts, opens a window. `windowsCreateNewProcessGroup` makes the child lead a
process group of its own.

`endsTreeAtExit` ends the child's whole process tree the moment the run sees the child exit, before its output has ended, the
tree a deadline ends (a Linux run's reaper's descendants, the Windows job, the process groups the run holds on macOS:
[MxSubprocessError](#mxsubprocesserror)). The result's `exitTreeEnd` ([Results](#results)) names each process of the tree that
still ran then, each ended, so a process the child left holding a pipe of the run ends with it, and the run returns at once,
naming it, rather than at its deadline. It is Go's `exec.Cmd.Wait` with `WaitDelay`, which closes the pipes a process outside
the child holds once the child has exited, with no grace: the run ends that process instead of waiting for it, and says which
it was. A deadline or `RunEnd` that ended the tree first leaves it nothing to do (`notAsked`), and the run is still a
`timeout`. On macOS a process that leads a session of its own is outside the run's tree, so a detach of the child is left
running and not named. `false` leaves what the child started running, as Go does. `runChildFedAfterLine` takes
`endsTreeAtExit` too, and its report's `exitTreeEnd` answers it.

### RunEnd

`RunEnd` is a service, the end of a run that its caller asks for, as Go's `context` is for `exec.CommandContext`.
`spawn RunEnd.create()` gives its owner, the cancel, which the scope that holds it ends (`shutdown()` then `wait()`), and its
`handle`, which a `Configuration` holds in `runEnd`, a `StreamingSubprocess` takes with `setRunEnd`, and `runChildFedAfterLine`
takes as `runEnd`. `end()`, sent from any green thread, ends the child of every run that holds the handle as its deadline would:
the child is asked for its dump where it has a `dumpGrace`, its whole process tree is ended, the run's own ends of the child's pipes are closed once the run has read every byte they held at the end (so a process outside the tree that holds them, on macOS one the child started, which leads a group of its own, does not hold the run, and nothing the child wrote before the end is lost), and `run()` throws `timeout` or
`treeNotEnded` carrying what the child had written (a `StreamingSubprocess`'s `wait` throws them too, and a fed child run reports
`ChildEnd.deadline`). The error carries the time the run took: `run()`'s duration, and for a `wait` the time that wait took,
where a `wait` deadline's carries its bound. It replies once the trees of the runs that took the handle before it are ended. A run
never waits on the service: it tells the service it holds the handle, and lets go once it has given its result, by messages that do
not reply, so a service's message or factory may run a child that holds one. A run whose message arrives after the end was asked
for has its child ended by the service as the message arrives; one that takes the handle of a service that has ended ends its
child itself as it starts; an end asked for after a run has given its result does nothing to it. Where the caller's own `endTree()`
ended the tree first, the `wait` gives the exit that end made. The owner's `shutdown()` is the end too, and so is `cancel()`, the
kind to post when another service's end is the run's end (`stop.notifyStopped(RunEnd.cancelOf(runEnd))`). A test holds a program at a point with it:
the program says it has reached the point, by a file it writes, and the test asks for the end then, where a deadline counted
from the spawn would race the program.

| Member | Returns | Description |
|--------|---------|-------------|
| `RunEnd.create()` | `RunEnd` | The state of an end that nothing has asked for, which `spawn` starts. |
| `end()` | `bool` | A message: ends the child of every run that holds the handle as its deadline would, and every later run's as it arrives, and replies once the trees of the runs that took the handle before it are ended: `true` where this call asked for the end, `false` where it was asked for already. |
| `cancel()` | — | A message that does not reply: ends the service as its owner's `shutdown()` does, which is the end. |
| `RunEnd.cancelOf(runEnd)` | `PostedMessage` | The message that posts `cancel()` to the `RunEnd` of `runEnd`, which only the library's module can make: `stop.notifyStopped(RunEnd.cancelOf(runEnd))`. |


### Environment, input and output

```maxon
union Environment
	inherit
	inheritUpdating(overrides EnvMap)
	custom(vars EnvMap)
end 'Environment'

union InputSource
	none
	inherit
	bytes(data String)
	file(path FilePath)
	hold
end 'InputSource'

union OutputDestination
	discard
	inherit
	collect(limitBytes ByteLimit)
	file(path FilePath)
end 'OutputDestination'
```

| Environment | The child sees |
|-------------|----------------|
| `inherit` | This process's environment |
| `inheritUpdating(overrides)` | This process's environment with `overrides` applied |
| `custom(vars)` | Exactly `vars` |

`EnvMap` is `Map with String, String`. On Windows variable names compare as `Process.envNameKey` folds
them, ignoring case: an override replaces the inherited variable of any spelling and the child sees the
override's spelling, and a map that names one variable in two spellings makes the spawn throw
`SubprocessError.spawnFailed`.

| InputSource | The child's stdin |
|-------------|-------------------|
| `none` | Closed; reads see end of input immediately |
| `inherit` | This process's stdin |
| `bytes(data)` | `data` whole, NUL bytes included, then end of input. A child that exits or closes its stdin before reading all of it ends the feed, and the run reports the child's own exit status |
| `file(path)` | The file's contents |
| `hold` | A pipe that stays open and silent until the child exits, so a read blocks |

| OutputDestination | The stream |
|-------------------|------------|
| `discard` | Dropped |
| `inherit` | Passed through to this process's stream |
| `collect(limitBytes)` | Captured into `MxCollectedOutput`, truncated at the `limitBytes` limit |
| `file(path)` | Written to a file |

A run feeds `bytes` input while it drains the child's output, so a child that writes before it
reads still receives its whole input, and a deadline fires while input is still pending.

A child inherits only the three standard streams its own configuration gives it; the files this process
holds open and the pipes of other spawns in progress at the same moment stay with this process.

### Results

`MxCollectedOutput` has public fields and a factory, `MxCollectedOutput.create(status, stdout:, stderr:, pid:,
durationMs:, usage:, exitTreeEnd:)`:

| Field / method | Type | Description |
|----------------|------|-------------|
| `status` | `TerminationStatus` | How the child ended |
| `stdout`, `stderr` | `String` | Collected output (empty unless collected) |
| `pid` | `int(0 to u64.max)` | The child's process id |
| `durationMs` | `DurationMs` | Wall time the run took |
| `usage` | `ProcessUse` | What the child used, as the reap that took it measured it: its processor time and its peak resident memory, each `unsupported` where the system gave none |
| `exitTreeEnd` | `ExitTreeEnd` | What the end of the tree at the child's exit did (`Configuration.endsTreeAtExit`) |
| `succeeded()` | `bool` | Exited with code 0 |
| `exitCode()` | `int(0 to u32.max)` | The raw code |

```maxon
union TerminationStatus
	exited(code ExitInt)
	signalled(code ExitInt)
end 'TerminationStatus'
```

```maxon
union ExitTreeEnd
	notAsked
	ended(left DescendantProcessArray)
	notEnded(left DescendantProcessArray, reason DescendantsEndError)
end 'ExitTreeEnd'
```

`notAsked` is a run that did not ask for the end, or whose deadline or `RunEnd` ended its tree first; `ended` names every process
of the tree that still ran when the child exited, each ended; `notEnded` names those it ended and why it could not end every one,
as `Process.endDescendants()` throws: `unlisted` where the host could not list the tree, and `survived(pid)` where one still ran
five seconds after its kill.

On Linux and macOS a child that a signal killed is `signalled(signal)`, carrying the signal number; every other
end is `exited(code)`. A Windows child that ended abnormally is `exited` with its NTSTATUS code. `isSuccess()`
is true for `exited(0)`; `code()` returns the number either way.

### MxSubprocessError

```maxon
union MxSubprocessError implements Error
	executableNotFound(name String)
	spawnFailed(reason String)
	busy
	ioFailed(reason String)
	timeout(elapsedMs DurationMs, stdout String, stderr String)
	treeNotEnded(cause TreeEndCause, stdout String, stderr String, osError OsErrorCode)
	detachRefused(osError OsErrorCode)
	inputTooLarge
	statusLost(stdout String, stderr String)
end 'MxSubprocessError'
```

`executableNotFound` is thrown on every target when the executable does not exist: a bare name no search
finds, or an `Executable.path` naming a missing file. `spawnFailed` is any other refusal to start the child —
a `file` stream that cannot be opened and a `workingDirectory` that does not exist included, though either
fails with a not-found code; its reason carries the OS error number (`os error 5`). A spawn whose pipe
cannot be made throws it with the error of the call that failed, `os error 4` when the process has too many
files open. On Linux a run whose reaper cannot be started (`/proc` not mounted, or `/proc/self/exe` not
executable) throws it too, with a reason that names `/proc/self/exe` and the error number, never as
`executableNotFound`.

`busy` is thrown when the operating system refuses to start an executable because it is open for writing.
Windows and Linux refuse; macOS starts it. The refusal is a sharing violation (`os error 32`) on Windows and
`ETXTBSY` on Linux. A `file` stream or `workingDirectory` that is busy stays `spawnFailed`, as it does for a missing one.

A NUL byte in the program name or path, an argument, the working directory, an environment variable's name
or value, or a `file` stream's path throws `spawnFailed` before any child starts, with a reason naming that
operand.

`timeout` carries the output the child had already produced when the deadline killed it, since that partial
text is usually the only evidence of why it hung. Both fields are empty when the layer that threw was not
collecting output, which is `StreamingSubprocess.wait`.

A deadline ends the child's whole process tree, and so does [`StreamingSubprocess.endTree()`](#streamingsubprocess).
What the tree is, and what holds it, is the host's. On Windows and Linux the tree is every process the child starts,
and every process they start, at any depth, whatever became of their parents: a process of the tree that starts one
with `runDetached()` makes it part of the tree, and it ends with it. On macOS the tree is the process groups the run
holds, and nothing else: a process that leaves its group is outside it. On every host a `runDetached()` that this
program makes belongs to none of its runs, and no run's end reaches it.

- **Windows:** the child is put in a job object that nothing leaves, and a process that breaks away from the job
  inside it (a fork of msys's `sh`) stays in it, so the tree is the job's members whether or not their parents still
  run.
- **Linux:** each run has a reaper, a process of the runtime that this program starts for the run and that starts the
  child, so the reaper is the child's parent: the child's `getppid`, its `/proc/<pid>/status` and `ps` name the
  reaper (`maxon-reaper`), not this program, and a run costs one process more. The reaper is a child subreaper, so
  every process the child starts is its descendant, and so is every one of theirs whose parent has exited. An end walks
  down from the reaper; each process it finds is opened by a pidfd and its start time, stopped, killed and waited for
  through that identity, so that a process which took a listed id is never signalled, and each is ended however it was
  started, a leader of a group or a session of its own included. The reaper of a run of this program is never an end's
  victim; the reaper of another program's run that an end reaches (a run made inside the tree, or one whose program has
  ended) is ended with the tree, and no end answers a reaper (`Process.endDescendants`, the frames of a test's exit
  gate), since whether one is still there when an end looks depends on when it saw its program end. It
  leaves at once when this program ends, leaving the tree running (a child's `PR_SET_PDEATHSIG` fires then, as its
  parent has ended), and once the run is released and nothing of its tree is left. A run's reaper is the program's own executable started
  again through `/proc/self/exe`, so a start throws `spawnFailed` where `/proc` is not mounted or that link cannot be
  executed, its reason naming `/proc/self/exe` and the error number, never `executableNotFound`; its first argument, a
  string that begins with the control byte 0x01, is reserved for the reaper, and a program started with such an
  argument and without both of the reaper's descriptors open exits with 127 and a message that names the reserved argument.
- **macOS:** each start leads its own group; a run's end reaches its child's group. The tree is the live members of
  the process groups the run holds: the group its child leads, which the run holds while the child is this program's child and not yet reaped, a zombie
  included, and once a wait has reaped it, while an anchor of this program is a member of the group. A group's id is
  signalled or listed only while it is held, so no signal reaches a process that took a freed id. A wait that reaps a child
  whose group still has another live member first puts an anchor into the group; the event queue's reap of a released
  or detached child leaves it a zombie until its group has no other live member. An anchor is the program's own
  executable started again, a process a run can cost: its standard input is a pipe from the program and its output the
  null device, it holds none of a run's pipes, and it exits when the program ends or once its group has no live member
  but itself. It is ended with its group, and no end answers an anchor, this program's or another's
  (`Process.endDescendants`, the frames of a test's exit gate). Its first argument is reserved as the reaper's is on
  Linux (the control byte 0x01, then `maxon-anchor`), and a program started with it and without a group's id exits
  with 127 and a message that names the reserved argument. An end opens each live member of the held groups by its
  unique id, then stops, kills and waits for each by that identity, newest first, the child last with its group, lists
  the groups again and repeats until each lists no live member but its holders, within five seconds, and reaps the
  child after the end. The look again is what reaches a child that a stopped member was forking: it is in neither a
  listing nor the group's kill while the kernel creates it, and its forking parent is listed until it is. The child's
  group is ended even when the child itself has already exited. **A process that leaves its group is outside the tree**,
  as macOS has no subreaper and no record of a tree that a process cannot leave by its own act: one that leads a group
  or a session of its own (`setsid`, `setpgid`, a `runDetached()` made inside the tree, and the child of a run that a
  Maxon program of the tree makes, which leads a group of its own) is left running by every end, and no end reports it.
  A stop that meets a process inside its exec is lost, and the process runs on in its new image until its kill, so the
  name an end reports for it (the frames of a test's exit gate) can be the image it was leaving.

When the tree cannot be fully ended (on Linux `/proc`
cannot be read or listed, on macOS the processes or a group cannot be listed, a process never confirms its stop,
a group that still had a live member when a wait reaped its leader could not be held, as no anchor could join it, or
a held group still lists a live member other than its holders, an
allocation fails, a process in the tree refuses its stop or kill, as one running as another user does, or a
killed process is still running five seconds later), the deadline throws `treeNotEnded`, after the child itself is reaped. Its
`cause` is `TreeEndCause.deadline(elapsedMs)`, and it
carries the output `timeout` carries on the same path and the error code of the step that failed as an
[`OsErrorCode`](/docs/stdlib/#names-a-library-signature-asks-for). On Linux and macOS a process still running after those
five seconds is sent one more kill, and the code is that kill's refusal (`EPERM`) or, when it is accepted,
`ETIMEDOUT`. Its reason is
`timed out after 5000ms, but the child's process tree could not be fully ended: os error <n>`.

A start throws `treeNotEnded` too. On macOS a start (`MxSubprocess.run`, `Configuration.run()`, a spawn of
[`StreamingSubprocess`](#streamingsubprocess)) whose child ran but whose exit the event queue refused to watch ends the
child's tree, as a deadline would, and fails: with `spawnFailed` where that end finished, and where it did not, with
`treeNotEnded` whose `cause` is `TreeEndCause.start`, since processes the child started may still run. It carries no
output, and its reason is
`the start failed after the child ran, but the child's process tree could not be fully ended: os error <n>`.

```maxon
union TreeEndCause
	deadline(elapsedMs DurationMs)
	start
end 'TreeEndCause'
```

`TreeEndCause` is what ended the tree of a `treeNotEnded`: a deadline that passed after `elapsedMs`, or a start that
failed after its child ran. The end of a run's [`RunEnd`](#runend) is its deadline, whose `elapsedMs` is the time the wait took. Its `displayReason()` is the opening of the error's reason (`timed out after <ms>ms`, or
`the start failed after the child ran`), and its `deadlineFired()` is true for `deadline`. The error's
`deadlineFired()` is true for a `treeNotEnded` whose cause is a deadline and false for a start's, and its `timedOut()`
is false for both.

`detachRefused` is what `runDetached()` throws on Windows when the job this program runs in does not allow
breakaway. It carries the `GetLastError` code, and its reason says to run the program outside that job or allow
breakaway on it.

`statusLost(stdout, stderr)` is what `MxSubprocess.run` and `StreamingSubprocess.wait` throw for a
child that has ended while another process took its exit status, so the status is unavailable, before any
deadline fired; once a deadline has fired the answer is `timeout` or `treeNotEnded` wherever the status went. It carries the
output `run` collected; `wait` throws empty fields. Whether the status is available
depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go.
On Linux it is also the answer of a run whose reaper was ended from outside before it relayed the child's status
(the reaper's report of the child's exit comes first, so the answer never depends on timing), and an end of that run's
tree then reaches only what descends from the child.

`displayReason()` renders any case as one line, such as
`timed out after 5000ms, and the kill was sent to the child's whole process tree`. `timedOut()` is true for
`timeout` and `deadlineFired()` for `timeout` and a deadline's `treeNotEnded`, so a caller can test for either without a
`match`.

`SpawnPreparation` — `none`, `standardStream`, `workingDirectory` — names the step of a spawn the runtime
records a failure at; a not-found code at `none` is what makes a failure `executableNotFound`, and a sharing violation at `none` what makes it `busy`.

### RunProcessError

```maxon
enum RunProcessError implements Error
	spawnFailed
	statusLost
	treeNotEnded
end 'RunProcessError'
```

The error the library-tier intrinsic `__Builtins.runProcess` throws: `spawnFailed` when its command names
nothing the host can start, `statusLost` when the child ended while another process took its exit status, and
`treeNotEnded` for a start that failed after its child ran and whose end of the child's tree did not finish, as a
start's `MxSubprocessError.treeNotEnded` (cause `start`).
A program starts processes through `Subprocess`, which reports its failures as `MxSubprocessError`.

### Spawn records

`SpawnEnvironment` and `StdioRuntimeTriple` are the operands `Subprocess` hands the runtime's spawn contract. A
program starts processes through `Subprocess` and builds neither.

| Member | Description |
|--------|-------------|
| `SpawnEnvironment.create(block String, source EnvSourceValue)` | The environment block and where the child's environment comes from, `EnvSource.parent` or `EnvSource.block`. One value because the two are one decision. Its fields are `block` and `source`. |
| `StdioRuntimeTriple.create(kind StdioKindValue, data String, limit ByteLimit)` | One stdio stream's kind, its payload and its byte limit. `data` is a path for a `file` stream and empty for a kind that has no payload; `limit` is read only for `collect`. Its fields are `kind`, `data` and `limit`. |

### StreamingSubprocess

A child whose standard streams stay open as pipes the caller drives, for a long-lived worker that answers
request after request. A read or a wait parks the calling green thread, so its siblings keep running. A spawn that
fails on macOS after its child ran, where its end of the child's tree did not finish, throws `treeNotEnded` with the
cause `TreeEndCause.start` ([MxSubprocessError](#mxsubprocesserror)).

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `StreamingSubprocess.spawn(executable, arguments:)` | `StreamingSubprocess` | `MxSubprocessError` | Spawn in the parent's working directory. |
| `StreamingSubprocess.spawnWithCwd(executable, arguments:, workingDirectory WorkingDirectory)` | `StreamingSubprocess` | `MxSubprocessError` | With a working directory. |
| `StreamingSubprocess.spawnWithEnvironment(executable, arguments:, workingDirectory WorkingDirectory, environment Environment)` | `StreamingSubprocess` | `MxSubprocessError` | With a working directory and an environment. |
| `StreamingSubprocess.spawnTraceable(executable, arguments:, workingDirectory WorkingDirectory, environment Environment, traced bool, standardInput StreamingInput = StreamingInput.pipe, standardOutput StreamingOutput = StreamingOutput.pipe, standardError StreamingErrorOutput = StreamingErrorOutput.pipe, endsTreeAtExit bool = false)` | `StreamingSubprocess` | `MxSubprocessError` | As `spawnWithEnvironment`, each standard stream a pipe unless the three stream parameters say otherwise (below). With `traced`, the child is created for a debugger, which this process becomes: on Windows it is the calling thread's debuggee, and on macOS its task is created suspended at its entry until a debugger takes it (`MachTask.attach`) and resumes it, and the child ends if this process ends before the resume, even when this process ignores SIGHUP; on Linux `traced` throws `spawnFailed`. The three stream choices work on every host. `endsTreeAtExit` ends the child's whole process tree the moment a `wait`, a `poll` or `release` sees the child exit, as `Configuration.endsTreeAtExit` does, and `exitTreeEnd()` answers what it ended. |
| `processId()` | `Pid` | `MxSubprocessError` | The child's operating-system process id. Throws once the handle is released. |
| `writeStdinLine(line String)` | — | `MxSubprocessError` | Write `line` and a newline, NUL bytes included. Throws `ioFailed` when the write fails, including a write to a child that has exited or closed its stdin. |
| `writeStdin(text String)` | — | `MxSubprocessError` | Write `text` exactly as given, NUL bytes included, for a framed protocol. Throws as `writeStdinLine`. |
| `takeStdout()` | `ChildOutputReader` | `MxSubprocessError` | Take the child's stdout out as a [`StreamReader`](#stream), once: a second take throws `ioFailed`, and so does a take once the handle is released and a take of a stdout that is not a pipe (`the child's stdout is inherited`). The reader shares no data with the child, so a coroutine or a service can read it beside the child's owner. |
| `takeStderr()` | `ChildOutputReader` | `MxSubprocessError` | As `takeStdout()`, for the child's stderr, which throws `ioFailed` as well when it is not a pipe (`the child's stderr goes onto its stdout`, or `the child's stderr is inherited`). Reading stderr beside stdout keeps a child that writes a lot of it from blocking on a full pipe. |
| `pollExit()` | `ExitPoll` | — | Whether the child has exited, without blocking or killing it: `running`, `exited(code)`, or `reapedElsewhere` when another process has taken its exit status, so this process cannot tell whether it still runs. Whether a status is available depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go. A released handle answers `running`. On Linux and macOS a child a signal killed reports `exited(128 + signal)`. |
| `pollTermination()` | `TerminationPoll` | — | As `pollExit()`, answering how the child ended: `signalled(signal)` for a child a signal killed on Linux and macOS, `exited(code)` otherwise. |
| `streamHasEnded(stream StdioStream)` | `bool` | — | Whether a read of the child's `stdout` or `stderr` has found the end of that stream, answering at once. A read latches the end, so reading the stream through its reader moves this to `true`; a stream nothing reads stays `false`. A read that failed and a released handle answer `true`. |
| `outputHasEnded()` | `bool` | — | Whether reads have found the end of both `stdout` and `stderr`: `streamHasEnded` for each. |
| `closeStdin()` | — | — | Close the child's stdin so it sees end of input. Idempotent. |
| `wait(deadline MxWaitDeadline = MxWaitDeadline.none)` | exit code | `MxSubprocessError` | Park the calling green thread until the child exits, or until `deadline` passes ([MxWaitDeadline](#mxwaitdeadline)): then it throws `timeout` and kills the child's whole process tree, or `treeNotEnded` when that tree cannot be fully ended. A child whose exit status went to another process throws `statusLost`, and a failed wait `ioFailed`. Both deadline errors carry empty output fields — a streaming child's bytes belong to the caller reading the streams. |
| `exitTreeEnd()` | `ExitTreeEnd` | `MxSubprocessError` | What the end of the child's tree at its exit did (`spawnTraceable`'s `endsTreeAtExit`, [Results](#results)), once a `wait` or a `poll` has seen the exit: `notAsked` before then, for a child that did not ask for it, and where a deadline, `endTree()` or `RunEnd` ended the tree first. |
| `endTree()` | `TreeEnd` | — | Ends the child's whole process tree at once, the kill a `wait` deadline sends but with no wait to expire, and returns once every process it killed has ended, waiting at most five seconds for them. The child may already have exited: what it left running is the tree: on Windows and Linux every process the child started and theirs at any depth, whatever became of their parents, and on macOS the process groups the run holds, as [MxSubprocessError](#mxsubprocesserror) states for each host. The answer is `ended` when the tree is gone, `survived(osError)` when the child is gone but part of its tree could not be ended or had not ended within those five seconds (its code as `treeNotEnded`'s, [MxSubprocessError](#mxsubprocesserror)), and `unconfirmed(reason)` when the kill was refused and no wait saw the child end within those five seconds, or the handle is released. |
| `setDumpGrace(grace MxWaitDeadline)` | — | — | Give the child the dump grace of `Configuration.dumpGrace`: from then on a `wait` deadline and `endTree()` first ask the child for the dump of its runtime's state and wait up to the grace for it to exit, so its dump reaches the standard error the caller reads. `none` asks for no dump. Nothing after `release()`. |
| `setLauncherRoute(route Option with LauncherRoute)` | — | `MxSubprocessError` | Give the child the launcher route of `Configuration.launcherRoute`: from then on a `wait` deadline and `endTree()` reach the child's program through it, the dump asked within the grace and the tree below the program's launcher ended before the child's own process. Throws what starting the route's command would. Nothing after `release()`. |
| `setRunEnd(runEnd Option with RunEnd.handle)` | — | — | Make the child's run one that the [`RunEnd`](#runend) of `runEnd`, where there is one, ends: its `end()` ends the child's tree as a `wait` deadline would, whether or not a `wait` is parked, at once where it was asked for already, and a `wait` that gives the child's exit after it throws what that deadline throws. Nothing after `release()`. |
| `release()` | — | — | Free the OS handle. Idempotent. Forgetting it leaks the handle and a process slot. A reader taken from the child throws `StreamError.closed` afterwards. |
| `released` | field | — | Whether the handle has been released. |

```maxon
union ExitPoll
	running
	reapedElsewhere
	exited(code ExitInt)
end 'ExitPoll'

union TerminationPoll
	running
	reapedElsewhere
	ended(status TerminationStatus)
end 'TerminationPoll'

union TreeEnd
	ended
	survived(osError OsErrorCode)
	unconfirmed(reason String)
end 'TreeEnd'

enum StdioStream
	stdout
	stderr
end 'StdioStream'
```

`ExitPoll.childIsKnownGone()` is true for `exited` alone: a `reapedElsewhere` child may still be running.
`TreeEnd.displayReason()` renders the answer as one line for a diagnostic.

What a streaming child's standard streams are is chosen by the last three parameters of `spawnTraceable`, each defaulting to `pipe`:

| Parameter | Type | Cases |
|-----------|------|-------|
| `standardInput` | `StreamingInput` | `pipe`: a pipe the caller writes with `writeStdin` and closes with `closeStdin`. `none`: the null device, whose first read sees end of input. `inherit`: this process's own standard input. A write to an input that is not a pipe throws `ioFailed`. |
| `standardOutput` | `StreamingOutput` | `pipe`: a pipe the caller reads. `inherit`: this process's own standard output. |
| `standardError` | `StreamingErrorOutput` | `pipe`: a pipe the caller reads. `ontoOutput`: a duplicate of the child's standard output, so the two arrive in the order written. `inherit`: this process's own standard error. |

A stream that is not a pipe reads as at its end, and `takeStdout` or `takeStderr` of it throws `ioFailed` naming where it goes.

`ChildPump.of(child, lineCap: LineCap = StreamMessageCap)` reads a streaming child's piped streams a line at a time, and a stream that is not a pipe is not read: it makes no event, not even `closed`. A line longer than `lineCap` is handed out as `said` pieces of at most `lineCap` bytes, each cut at a UTF-8 character boundary (the bytes of a character the cut passes through start the next piece), and the stream is read on, so a child that writes one never blocks on a full pipe. A sink therefore hears such a line through `heard`; no `broke` event reports it.

A read through a reader parks until bytes or the end of the stream arrive. An owner that must stay
responsive hands each reader to a service of its own, one per stream, and `awaitAny`s over `async` calls
awaiting the services' reads beside a timer coroutine; a deadline then ends the child's process tree, which
ends its streams and the reads parked on them.

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	var child = try StreamingSubprocess.spawn(Executable.name("git"), arguments: args) otherwise (e) 'spawn'
		print("{e.displayReason()}\n")
		return 1
	end 'spawn'
	var output = try child.takeStdout() otherwise return 1
	let read = try output.readLine() otherwise return 1
	let line = match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
	let code = try child.wait() otherwise (e) 'wait'
		print("{e.displayReason()}\n")
		return 1
	end 'wait'
	let state = match child.pollExit() 'poll'
		running gives "running"
		reapedElsewhere gives "reaped elsewhere"
		exited(c) gives "exited {c}"
	end 'poll'
	child.release()
	print("{line.startsWith("git version")} {code} {state}\n")
	return 0
end 'main'
```

With `git` on `PATH`, it prints `true 0 exited 0`.

## SharedMemory

A `SharedSegment` is a noncopyable, named block of memory that several processes map at once: one publishes it under a
name, another adopts the same name and sees the same bytes. Available on `x64-windows` (Win32 section
objects), `arm64-macos` (`shm_open` and `mmap`) and both Linux targets (a `/dev/shm` file and `mmap`);
refused at compile time elsewhere.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SharedSegment.create(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a section of `bytes` bytes under `name` and map it, adopting one already published under that name. |
| `SharedSegment.publish(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a NEW section of `bytes` bytes under `name` and map it; a name already published is refused with `createFailed`. |
| `segmentName()` | `String` | — | The name another process maps it by. |
| `readWord(offset SegmentOffset)` | `SegmentWord` | `SharedMemoryError` | The 64-bit word `offset` bytes in. |
| `writeWord(offset SegmentOffset, value SegmentWord)` | — | `SharedMemoryError` | Write a 64-bit word `offset` bytes in. |
| `copyOut(offset SegmentOffset, byteCount SegmentByteCount)` | `ByteArray` | `SharedMemoryError` | An independent copy of a byte range. |

`readWord` is an acquire load and `writeWord` a release store, so a word is how one process announces
bytes to another: once `readWord` returns a value another process wrote with `writeWord`, every write that
process made before it is visible, including a range read afterwards with `copyOut`.

Offsets are in bytes, not words. Every access is checked against the section's size: a word (8 bytes) or a
`copyOut` range (`offset + byteCount`) that would reach past the end throws `SharedMemoryError.outOfBounds`
and touches nothing.

**`create` adopts a name that is already published**, keeping the size that section already has; on every
target one smaller than `bytes` is refused with `SharedMemoryError.createFailed`. Two processes creating one
name at once both succeed, one publishing and one adopting. On Linux and macOS a section whose publisher exited
without its drop running is still published, and `create` adopts it. **`publish` only publishes**: a caller that needs
a fresh section gets one, or `createFailed` when the name is taken. **Dropping a segment withdraws the name only when this
segment published it**: an adopter's drop leaves the name published for as long as the publisher holds it.

| Type | Definition |
|------|------------|
| `SegmentByteCount` | `int(1 to u32.max)` — never zero |
| `SegmentOffset` | `int(0 to u32.max)` |
| `SegmentWord` | `int(i64.min to i64.max)` |

```maxon
union SharedMemoryError implements Error
	createFailed
	mapFailed
	invalidName
	outOfBounds
end 'SharedMemoryError'
```

`createFailed`: the name is published by a section smaller than `bytes` (`create`) or is published at all
(`publish`), or the host refuses the name or the size.
`invalidName`: the name is empty, longer than 31 bytes, or holds a `/`, a `\` or a NUL byte. The rule is the
same on every target (31 bytes is macOS's limit), so a name that works on one host works on all of them.
`mapFailed`: no address space for the view. `outOfBounds`: a `readWord`, `writeWord` or `copyOut` would
reach past the end of the section.

A segment has no `close()`: its drop unmaps the view, closes the handle and, for the segment that published the name,
withdraws it, so the section goes when its last owner does. End the owner's scope, or pass the segment to a function that
consumes it, to release it sooner. A section stays alive while any view of it is mapped, and on Linux and macOS the name
outlives a process whose drop did not run until it is withdrawn or the machine restarts.

```maxon
function main() returns ExitCode
	var segment = try SharedSegment.create("docs-demo-segment", bytes: 4096) otherwise (e) 'failed'
		print("no segment: {e}\n")
		return 1
	end 'failed'
	try segment.writeWord(8, value: 42) otherwise return 2
	let word = try segment.readWord(8) otherwise return 2
	let copied = try segment.copyOut(8, byteCount: 8) otherwise return 2
	print("{segment.segmentName()} {word} {copied.count()}\n")
	return 0
end 'main'
```

Output: `docs-demo-segment 42 8`.

## Debuggee

The debugger surface: `DebugPort` drives a debuggee through the Win32 debug API on Windows,
`ProcessTrace` drives one through `ptrace` on Linux, and `MachTask` drives one through its Mach task on macOS.
The types compile on every native target; an operation that reaches the debug channel of another host panics.
`DebugPort` and `ProcessTrace` each own a scratch region they reserve at `create()` (`isReady()` reports whether
they did) and release at `close()`; an operation after `close()` panics. `MachTask` reserves its region at `attach`.

A transfer through `readMemory` or `writeCode` moves at most `DebugTransferBytes` (512) bytes. A longer one
throws `unreadable` or `unwritable` before the debuggee is touched, and a transfer of 0 bytes returns at once.
`transferSizeOf(count TransferByteCount)` answers which of the three a count is: a `TransferSize` of
`nothing`, `withinTheWindow` or `pastTheWindow`.

```maxon
enum DebuggeeError implements Error
	unreadable
	unwritable
	outOfBounds
end 'DebuggeeError'
```

`unreadable`: memory or registers the OS refused to read, or a read past the window.
`unwritable`: a write the debuggee refused, a write past the window, or a register block of the wrong size.
`outOfBounds`: a `RegisterBlock` offset off a word boundary or past the end.

### RegisterBlock

Every register set a debuggee hands back is a `RegisterBlock`: a record of 64-bit words read at word-aligned
byte offsets.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `word(offset RegisterOffset)` | `RegisterWord` | `DebuggeeError.outOfBounds` | The word at byte `offset`, a multiple of 8 below the block's size. |
| `with(offset RegisterOffset, word RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new block with that word replaced; the receiver keeps its words. |
| `programCounter()`, `stackPointer()`, `framePointer()` | `RegisterWord` | `DebuggeeError.outOfBounds` | `rip`, `rsp` and `rbp` of a Windows x64 `CONTEXT`. |
| `flags()` | `RegisterWord` | `DebuggeeError.outOfBounds` | `EFlags` of a Windows x64 `CONTEXT`. |
| `gpr(index Win64GprIndex)` | `RegisterWord` | `DebuggeeError.outOfBounds` | General-purpose register `index` of a `CONTEXT`, in its order `rax`, `rcx`, `rdx`, `rbx`, `rsp`, `rbp`, `rsi`, `rdi`, `r8` to `r15`. |
| `xmmLane(index Win64XmmIndex)` | `RegisterWord` | `DebuggeeError.outOfBounds` | The low 64 bits of `xmm<index>` of a `CONTEXT`. |
| `withProgramCounter(address RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new `CONTEXT` with `rip` replaced. |
| `withFlags(flags RegisterWord)` | `RegisterBlock` | `DebuggeeError.outOfBounds` | A new `CONTEXT` with `EFlags` replaced. |

The `CONTEXT` accessors throw `outOfBounds` for a block of any other size.

### DebugPort

`DebugPort` holds the event the debuggee last reported; `continueEvent` and `eventThread` refer to it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `DebugPort.create()` | `DebugPort` | — | A port with its scratch region reserved. |
| `isReady()` | `bool` | — | True while the scratch region is held. |
| `close()` | — | — | Release the scratch region. |
| `waitEvent(budgetMs DebuggeeWaitMs)` | `DebugPortEvent` | — | Wait up to `budgetMs` for the next debug event. |
| `eventThread()` | `DebuggeeThreadId` | — | The thread that reported the last event. |
| `continueEvent(disposition DebugDisposition)` | `bool` | — | Let the debuggee run on from the last event, `handled` or `unhandled`; true when the OS accepted it. |
| `readMemory(process DebugHandle, address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the debuggee's memory; a short read throws. |
| `writeCode(process DebugHandle, address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` into code: lift the page protection, write, restore it and flush the instruction cache. |
| `readContext(thread DebugHandle)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's `CONTEXT`: control, integer and floating-point registers. |
| `writeContext(thread DebugHandle, context RegisterBlock)` | — | `DebuggeeError.unwritable` | Set the thread's `CONTEXT` from a block of `CONTEXT` size. |
| `suspend(thread DebugHandle)`, `resume(thread DebugHandle)` | `bool` | — | Suspend or resume the thread; true on success. |
| `breakIn(process DebugHandle)` | `bool` | — | Make the debuggee raise a breakpoint. |
| `detach(processId DebuggeeProcessId)` | `bool` | — | Stop debugging the process and let it run. |

`DebugHandle` is an OS handle a `DebugPortEvent` carries. `DebugDisposition` is `handled` or `unhandled`.

| `DebugPortEvent` case | Meaning |
|-----------------------|---------|
| `timedOut` | The budget passed with the debuggee silent. |
| `processCreated(processId, thread, process, threadHandle, imageBase)` | The debuggee started; `process` and `threadHandle` are its `DebugHandle`s. |
| `threadCreated(thread, threadHandle, startAddress)` | A thread started. |
| `threadExited(thread)` | A thread ended. |
| `processExited(thread, exitCode)` | The debuggee ended with `exitCode` (`DebuggeeExitCode`). |
| `libraryLoaded(thread)` | A DLL loaded. |
| `exception(thread, code, address)` | An exception, with its `DebuggeeFaultCode` and address. |
| `other(thread)` | Any other debug event. |

### ProcessTrace

`ProcessTrace` addresses the debuggee by process and thread id.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ProcessTrace.create()` | `ProcessTrace` | — | A tracer with its scratch region reserved. |
| `isReady()` | `bool` | — | True while the scratch region is held. |
| `close()` | — | — | Release the scratch region. |
| `configure(process DebuggeeProcessId)` | `bool` | — | Trace new threads of `process` too, and kill it when the tracer exits. |
| `wait(budgetMs DebuggeeWaitMs, target TraceWaitTarget)` | `TraceReport` | — | Wait up to `budgetMs` for the target to report: `TraceWaitTarget.process(id)`, any thread of process `id`, or `TraceWaitTarget.thread(id)`, that thread alone. |
| `resume(thread DebuggeeThreadId, signal DebuggeeSignal, stepping bool)` | `bool` | — | Continue the thread, or single-step it when `stepping`, delivering `signal`; `NoTraceSignal` (0) resumes it silently. |
| `detach(thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Stop tracing the thread, delivering `signal`. |
| `cloneChild(parent DebuggeeThreadId)` | `DebuggeeThreadId` | `DebuggeeError.unreadable` | The id of the thread `parent` started, read while `parent` is stopped at the `cloneEvent` that reported it. The kernel has traced that thread since its birth, before its own first stop is reported. |
| `threadState(process DebuggeeProcessId, thread DebuggeeThreadId)` | `TraceThreadState` | — | What `/proc` says of one thread of `process`. |
| `signalThread(process DebuggeeProcessId, thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Send `signal` to one thread. |
| `signalWasSentByKill(thread DebuggeeThreadId)` | `bool` | — | True when the signal that stopped the thread came from `kill`. |
| `readMemory(process DebuggeeProcessId, address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the debuggee's memory. |
| `writeCode(thread DebuggeeThreadId, address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` a word at a time, keeping the bytes around it. |
| `registers(thread DebuggeeThreadId)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's general registers, as the kernel lays them out for the architecture. |
| `setRegisters(thread DebuggeeThreadId, block RegisterBlock)` | — | `DebuggeeError.unwritable` | Set them from a block of that size. |
| `vectorRegisters(thread DebuggeeThreadId)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's floating-point and vector registers. |

Three free functions signal a process on Linux and macOS; on another host each panics.

| Function | Returns | Description |
|----------|---------|-------------|
| `signalProcess(process DebuggeeProcessId, signal DebuggeeSignal)` | `bool` | Send `signal` to the process; true when it was delivered. |
| `continueProcess(process DebuggeeProcessId)` | `bool` | Send the process `SIGCONT`, which resumes a stopped one. |
| `stopProcess(process DebuggeeProcessId)` | `bool` | Send the process `SIGSTOP`. |

Three public constants name where the general-register block keeps the registers a frame walk starts from,
as byte offsets for the architecture the program is built for:

| Constant | arm64 | x64 |
|----------|-------|-----|
| `TraceFramePointerOffset` | 232 (`x29`) | 32 (`rbp`) |
| `TraceStackPointerOffset` | 248 (`sp`) | 152 (`rsp`) |
| `TraceProgramCounterOffset` | 256 (`pc`) | 128 (`rip`) |

| `TraceReport` case | Meaning |
|--------------------|---------|
| `nothing` | The budget passed with the debuggee silent. |
| `exited(thread, code)` | The thread exited with `code`. |
| `killed(thread, status)` | A signal ended the thread; `status` is the raw wait status. |
| `stopped(thread, signal, event)` | The thread stopped with `signal`; `event` is a `TraceEvent`: `signalStop`, `cloneEvent` (it started a thread) or `otherEvent`. |

`arrived()` is true for every case but `nothing`.

| `TraceThreadState` case | Meaning |
|-------------------------|---------|
| `absent` | `/proc` holds no record of the thread. |
| `present(code)` | The thread's record; `code` starts with its state letter. |

`hasLeft()` is true for `absent` and for a thread that is a zombie (`Z`) or dead (`X`).
`isIn(state TraceProcessState)` is true for a present thread in that state: `running` (state `R`), `uninterruptible`
(state `D`) or `traceStopped` (state `t`, a thread stopped for its tracer).

### MachTask

`MachTask` holds a send right to another process's task and a scratch region. A child that
`StreamingSubprocess.spawnTraceable` starts with `traced` is suspended at its first instruction until its task
is resumed. The task is given only for a program signed with the `get-task-allow` entitlement, which every
program the compiler builds to run itself carries, and to a user who may debug (`sudo DevToolsSecurity -enable`
and the `_developer` group). A `MachThread` is a send right to a thread's port, which the last owner gives back.
Every right a `MachTask` holds is given back by its last owner's drop, the claim of its exceptions included: the drop
puts the task's exception ports back first. `close()` does the same early.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `MachTask.attach(processId DebuggeeProcessId)` | `MachTask` | `MachError.refused`, `.noScratch` | Take the task of the process. |
| `name()` | `RegisterWord` | — | The name of the task's port in this process, the same for every right this process holds to it at once. |
| `suspend()`, `resume()` | `bool` | — | Hold or release every thread of the task; holds count, and each needs its `resume`. |
| `threads()` | `MachThreadArray` | — | The task's threads now; the kernel's list is given back. |
| `identity(thread MachThread)` | `Option with MachThreadIdentity` | — | The thread's `threadId`, unique while the system runs, and `threadHandle`, the base of its thread-specific data (0 until libpthread has started it); none for a thread that has ended. A thread is named by its id across exceptions: its port's name may change once no right to it is held. |
| `suspendThread(thread MachThread)`, `resumeThread(thread MachThread)` | `bool` | — | Hold or release one thread apart from the task; false for a thread that has ended. |
| `state(thread MachThread, flavor MachStateFlavor)` | `MachRegisterWords` | `DebuggeeError.unreadable` | The thread's registers of the flavor, as words: `general` (`ARM_THREAD_STATE64`: `x0` to `x28`, `fp`, `lr`, `sp`, `pc`, then `cpsr`), `vector` (`ARM_NEON_STATE64`: `v0` to `v31`, two words each, then `fpsr` and `fpcr`) or `debug` (`ARM_DEBUG_STATE64`, `mdscr_el1` last). |
| `setState(thread MachThread, flavor MachStateFlavor, words MachRegisterWords)` | — | `DebuggeeError.outOfBounds`, `.unwritable` | Set them from words of the flavor's count. |
| `setSingleStep(thread MachThread, stepping bool)` | — | `DebuggeeError.unreadable`, `.unwritable` | Arm or disarm the single step (`mdscr_el1.SS`): the next instruction the thread runs ends in a `breakpoint` exception whose `subcode` is 0. |
| `readMemory(address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the task's memory. |
| `writeCode(address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` over code or writable data. A page that takes the write as it is, as data does, is written so; a page of code becomes a private writable copy, is written, is made executable again, and the instruction caches over it are flushed. Only code and writable data may be written. |
| `claimExceptions()` | — | `MachError.unclaimed` | Have the task raise its bad accesses, bad instructions, arithmetic and software exceptions and breakpoints to a port this process receives on, keeping the ports it replaces. The claim holds a right of its own to the task. |
| `exceptionPorts()` | `MachExceptionHandlerArray` | — | The task's handlers of those exceptions now, the claim's port while it holds them; none for a task that has ended. |
| `receive(budgetMs DebuggeeWaitMs)` | `Option with MachException` | — | Wait up to `budgetMs` for an exception; 0 takes only one already raised. Its thread stays stopped until `reply`. |
| `reply(exception MachException, handled bool)` | `bool` | — | Answer the exception: `handled` resumes its thread as the debugger left it; otherwise the exception is handed on and the program gets its signal. False when the answer could not be sent. |
| `releaseExceptions()` | — | — | End the claim, if there is one: the exception ports it replaced are put back and every right of the claim given back, while the task stays held. An exception raised to the claim and not yet received is handed on. |
| `close()` | — | — | End the claim, and give back the task and the scratch region. |

A `MachException` has `thread` (`MachThread`), `kind` (`MachExceptionKind`: `badAccess`, `badInstruction`,
`arithmetic`, `software` or `breakpoint`, whose `number()` is Mach's `EXC_*` number of it), and the two 64-bit codes `code` and `subcode`. A breakpoint's
`subcode` is the address of its `brk`, where the thread's `pc` stands; a finished single step's is 0. A
`MachException` dropped without a `reply` hands the exception on. `MachError` is `refused` (the system refused
the task), `noScratch` or `unclaimed` (the task's exception ports could not be set).

A `MachExceptionHandler` has `mask` (the `EXC_MASK_*` bits of the exceptions it takes), `portName` (the name in
this process of the port they are raised to: 0 for none, `0xFFFFFFFF` for a port that has died), `behavior` (an
`EXCEPTION_*` behavior) and `flavor` (the thread state sent with them); it holds a send right to the port while it is
held. `machPortNameHeld(name RegisterWord)` returns whether this process's port space holds the name: a right's name
stays until its last reference is given back, so a name still held once its owner gave everything back is a leaked right.

| Type | Definition |
|------|------------|
| `DebuggeeAddress`, `DebuggeeThreadId`, `DebuggeeProcessId`, `TransferByteCount` | `int(0 to u64.max)` |
| `DebuggeeByteCount` | `int(0 to 0x40000000)` |
| `DebuggeeWaitMs` | `int(0 to 0xFFFFFFFF)` |
| `DebuggeeExitCode`, `RegisterWord` | `int(i64.min to i64.max)` |
| `DebuggeeFaultCode` | `int(0 to u32.max)` |
| `DebuggeeSignal` | `int(0 to 255)` |
| `RegisterOffset` | `int(0 to 0xFFFF)` |
| `Win64GprIndex`, `Win64XmmIndex` | `int(0 to 15)` |

## Sampler

A sampling profiler's view of another process, on every native target. `SampledProcess` stops a thread
briefly, copies its registers and the top of its stack, and lets it run on; `SampleTimer` paces the samples.
A thread is stopped through its thread handle on `x64-windows`, its Mach thread port on `arm64-macos`, and
`ptrace` on `arm64-linux` and `x64-linux`.

| `SampledProcess` member | Returns | Throws | Description |
|-------------------------|---------|--------|-------------|
| `SampledProcess.open(pid Pid)` | `SampledProcess` | `SamplerError.noSuchProcess`, `.noScratch`, `.accessDenied`, `.threadNotPinned` | Open process `pid` for sampling and reserve its scratch regions. `accessDenied`: macOS refused the process's task port, or Linux refused to trace it. `threadNotPinned`: on Linux the calling green thread could not be pinned to its machine, which `ptrace` needs because it answers only the OS thread that attached. On Linux, a main thread in uninterruptible sleep is waited on for up to 10 seconds and then taken as traceable. |
| `SampledProcess.cyclesAreNanoseconds()` | `bool` | — | True on macOS and Linux, where `cycles` and `suspendedCycles` are CPU nanoseconds; false on Windows, where they are the thread's cycle counter. |
| `SampledProcess.foreignCodeKeepsTheFrameChain()` | `bool` | — | True on macOS and Linux, where a frame-pointer walk may continue through code outside the sampled program; false on Windows. |
| `threads()` | `SampledThreadArray` | — | Open every thread the process has now. Each stays open until `release` or `close`. |
| `release(thread SampledThread)` | — | — | Close one thread this sampler opened. |
| `cycles(thread SampledThread)` | `SampleCycles` | `SamplerError.unknownThread`, `.signalTrampolineUnavailable` | CPU time the thread has consumed, in the unit `cyclesAreNanoseconds()` names. On macOS and Linux a running thread is stopped to read it, and the next `capture` of that thread answers from the same stop. `signalTrampolineUnavailable`: on macOS the stop needs `signalTrampoline()` and it is `unplaced`. |
| `capture(thread SampledThread)` | `SampleCapture` | `SamplerError.unknownThread`, `.callingThread`, `.signalTrampolineUnavailable` | Sample one thread. `unknownThread` refuses a thread `threads()` did not hand out or `release` let go; `callingThread` refuses the thread making the call, which would stop itself; `signalTrampolineUnavailable` is thrown on macOS as by `cycles`. On Linux a thread in uninterruptible sleep answers `unreadable`. On macOS a thread stopped in the signal trampoline while it holds the signal's context (anywhere in a maxon program's `rt.sigreturn`, from its entry to its end; at the first instruction of libSystem's `_sigtramp`) is captured with the registers of the code the signal interrupted, read from that context, and its stack is copied from that code's stack pointer. |
| `modules()` | `SampledModuleArray` | `SamplerError.moduleListUnavailable` | The modules loaded in the process: the module snapshot on Windows, retried for up to 1.5 seconds until the loader has finished initialising the process (a never-run executable's loader can take about 380 ms), and the dyld image list on macOS, retried for up to 200 ms until dyld reports libSystem initialised; either throws `moduleListUnavailable` once its deadline passes. On macOS the list therefore holds every image the loader maps before the program's entry point, and an image whose entry cannot be read is left out, so a process that is exiting can answer a partial list. On Linux, whose images are static, an empty array while the process lives. |
| `trackSavedFrames(location SavedFrameLocation)` | — | — | x64-windows only. Where the sampled program's runtime records its last Maxon frame around each call into a system DLL. Each later `capture` reads that record while the thread is stopped and copies a second stack window from it, answered as `SampledStack.savedFrame`. A new sampler is `untracked`. |
| `signalTrampoline()` | `SignalTrampoline` | — | Where the code a thread runs while a signal is delivered to it lies. On macOS it is the program's own `rt.sigreturn` where its executable's symbol table names one, as a program maxon builds does, spanning the trampoline's size; otherwise libsystem_platform's `_sigtramp`, found in that image's symbol table and ending at the next entry of its function starts. It is kept once located, is `absent` until libSystem has initialised, and is `unplaced` when it cannot be located. `absent` on Windows and Linux. |
| `close()` | — | — | Close every open thread, the process and the scratch regions. On Linux it detaches every thread it stopped, then unpins the calling green thread; call it on the green thread that opened the sampler. |
| `clone()` | — | — | Panics: a sampler owns one process's handles, so it is held in one place. |

On Linux a thread that cannot be detached within 10 seconds has its process killed rather than left
stopped, and stderr carries one line per process:
`sampler: thread <tid> of process <pid> could not be detached within 10000 ms, so the process was killed rather than left stopped`.

| `SampleCapture` case | Meaning |
|----------------------|---------|
| `threadGone` | The thread exited. |
| `unreadable(reservation, suspendedCycles)` | The thread was stopped, and its registers were unreadable. |
| `captured(stack)` | A `SampledStack`. |

A `SampledStack` has `programCounter`, `framePointer` and `stackPointer`; `linkRegister`, a `LinkRegister`
that `holds(address)` on macOS and is `absent` on Windows and Linux; `reservation`, a
`StackReservation`; `suspendedCycles`, the thread's CPU time read while it was stopped; and `window`, a
`StackWindow` holding up to 64 KiB copied from the thread's stack. On x64-windows it also has `savedFrame`, a
`SavedFrame`. A `StackWindow` owns its bytes, so it stays readable after `close()` and after later captures:
`byteCount()` is the bytes copied, and `word(offset StackWindowOffset)` is the word `offset` bytes in, throwing
`SamplerError.outOfWindow` outside the copy.

`SavedFrame` and `SavedFrameLocation` exist on x64-windows only. A `SavedFrame` is the last Maxon frame the
sampled program's runtime recorded before a call into a system DLL, whose code keeps no frame-pointer chain.

| `SavedFrame` case | Meaning |
|-------------------|---------|
| `saved(programCounter, framePointer, stackPointer, window)` | The thread was stopped outside the program's code inside a recorded call. `programCounter` is the return address into the Maxon caller, `stackPointer` and `framePointer` are the caller's, and `window` holds up to 64 KiB copied from `stackPointer`. |
| `absent` | The sampler is `untracked`, the thread was stopped inside the program's code, or no call was recorded. |

| `SavedFrameLocation` case | Meaning |
|---------------------------|---------|
| `recordedAt(codeBase, codeBytes, slotBase, recordField)` | A program with a scheduler: each thread's record is `recordField` bytes into its machine record, found through the thread-local slot whose offset is the word at `slotBase`. `[codeBase, codeBase + codeBytes)` is the program's code. |
| `fixedAt(codeBase, codeBytes, record)` | A program without a scheduler, which has one Maxon thread: the record is the three words at `record`. |
| `untracked` | No record is read. |

| `StackReservation` case | Meaning |
|-------------------------|---------|
| `base(address)` | The base of the reservation the stack lives in, unique to each live stack. Windows reports it. |
| `unreported` | The reservation is unknown, as on macOS and Linux. |

| `SignalTrampoline` case | Meaning |
|-------------------------|---------|
| `spanning(start, limit)` | The trampoline occupies `[start, limit)`. |
| `unplaced` | The process has a trampoline that could not be located. |
| `absent` | Every answer on Windows and Linux, and on macOS until libSystem has initialised. |

`contains(address RegisterWord)` is true when `address` lies in a `spanning` trampoline. `placed()` returns the
trampoline, throwing `SamplerError.signalTrampolineUnavailable` when it is `unplaced`. `LinkRegister`'s
`isWithin(code SignalTrampoline)` is true when it `holds` an address `code` contains.

`SampledThread` has a public `id` (`SampledThreadId`). `SampledModule` has `base`, `limit`, `name` and
`fileType`. On Windows each UTF-16 unit above ASCII in the name reads as `?`, and `fileType` is 0; on macOS
the name is the last component of the image's path and `fileType` is its Mach-O header's file type (2 for
the executable).

| `SampleTimer` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `SampleTimer.create(interval SampleIntervalNanos)` | `SampleTimer` | — | A periodic timer on the clock of `Clock.nowNanos()`, whose first deadline is `interval` after `create`. |
| `wait()` | — | — | Park the calling green thread until the next deadline, as `sleep` parks it, so the other coroutines of its strand (a drain of the sampled child's output started with `async`) run meanwhile: each deadline is the previous one plus the interval, so the samples keep their rate, and a deadline already passed yields to them instead. Panics after `close()`. |
| `close()` | — | — | Mark the timer closed. |

```maxon
enum SamplerError implements Error
	noSuchProcess
	noScratch
	unknownThread
	outOfWindow
	moduleListUnavailable
	signalTrampolineUnavailable
	callingThread
	accessDenied
	threadNotPinned
end 'SamplerError'
```

`SampleCycles`, `SampledThreadId` are `int(0 to u64.max)`; `SampleIntervalNanos` is `int(1 to u64.max)`;
`StackWindowOffset` is `int(0 to i64.max)`; `SampledThreadArray` and `SampledModuleArray` are arrays of
`SampledThread` and `SampledModule`. The module is declared under `#if not os(Wasi)`, so its names exist on
every native target.
