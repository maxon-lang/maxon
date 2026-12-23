---
title: Files, Processes & I/O
description: Files, paths, directories, the console, command-line arguments, logging, processes, and shared memory.
sidebar:
  order: 4
---

## File

`File` reads, writes, renames, deletes and inspects files. Every method is static and takes a
[FilePath](#filepath). On Windows a path of any length works, past the legacy 260-unit limit included, and `CONOUT$`
and `CONIN$` (or `CON`) are the console, written and read as UTF-8 as standard output and standard input are ([Console](#console)).

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `File.readText(path FilePath)` | `String` | `FileAccessError` | The whole file as text, read to its end — bytes appended while it is read are included. |
| `File.readBinary(path FilePath)` | `ByteArray` | `FileAccessError` | The whole file as bytes, read the same way. |
| `File.readRange(path FilePath, offset Count, length Count)` | `ByteArray` | `FileAccessError` | The `length` bytes of the file from `offset`, or those up to its end where it ends before, read without the bytes before `offset`. |
| `File.openRead(path FilePath)` | `FileStreamReader` | `FileAccessError` | Open the file for reading through a [StreamReader](#stream): lines, exact byte counts and the rest of the file. A read that fails throws `StreamError.failed`. `reader.source.close()` closes the file early. |
| `File.writeText(path FilePath, content String, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. |
| `File.createText(path FilePath, content String)` | — | `FileWriteError` | Create a file that must not exist yet, then write. An existing file is `alreadyExists` and is left as it was. A failed write deletes the new file and throws the write's error; when that delete fails too, it throws `partialFileLeft`. |
| `File.writeBinary(path FilePath, content ArrayView with Byte, mode FilePermission = .normal)` | — | `FileWriteError` | Create or truncate, then write. A `ByteArray` is given as a whole view, and a slice of one writes just that slice. |
| `File.replace(path FilePath, content ArrayView with Byte, guarantee FileGuarantee)` | — | `FileReplaceError` | Create a missing file or replace an existing file in one rename. Choose [atomic or durable replacement](#fileguarantee). |
| `File.exists(path FilePath)` | `bool` | — | True when a file exists at `path`. |
| `File.delete(path FilePath)` | — | `FileAccessError` | Delete a file. On Windows an executable that a process runs, or ran a moment ago, is `busy`: Windows releases an ended process's image a moment after the process's end, with no signal of it, so `Directory.removeTree(path, waitForBusy:)` removes one that has just run. |
| `File.rename(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file, replacing any existing destination in one step, so a reader of `to` never sees a partly written file. |
| `File.renameNew(from FilePath, to FilePath)` | — | `FileRenameError` | Move a file to a destination that must not exist. An existing `to` is `alreadyExists` and is left as it was; the check and the move are one step, so of several processes renaming onto one path exactly one succeeds. |
| `File.info(path FilePath)` | `FileInfo` | `FileAccessError` | Size, timestamps and attributes, from one OS call. |
| `File.mode(path FilePath)` | `FileMode` | `FileAccessError` | The kind (a `FileKind`) and the permission bits (`FilePermissions`) of the file, of what a symbolic link names, as Go's `os.Stat` reads them. |
| `File.linkMode(path FilePath)` | `FileMode` | `FileAccessError` | The same, of a symbolic link itself, as Go's `os.Lstat` reads them. |
| `File.readLink(path FilePath)` | `String` | `FileLinkError` | The text a symbolic link holds, as Go's `os.Readlink` reads it; on Windows a mount point's too. A path that is no link throws `notALink`. |
| `File.setTimes(path FilePath, accessedTime: Timestamp, modifiedTime: Timestamp)` | — | `FileAccessError` | Set the times the file was last read and last written, to the file system's resolution, as Go's `os.Chtimes`. |

### Types

| Type | Definition |
|------|------------|
| `FileSize` | `int(0 to u64.max)` — bytes |
| `Timestamp` | a record of `seconds` (`UnixSeconds`, negative before 1970) and `nanos` (`NanosOfSecond`): a moment on the file system's clock |
| `FileCreatedTime` | a union: `time(stamp Timestamp)`, or `notReported` where the system records no birth time |
| `FileStamp` | a union: `absent`, or `present(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime)`; `FileStamp.of(path)` reads it with `File.info`, a missing file or a directory `absent`, and throws `FileAccessError`; `exists()` is whether it is `present`, `changedSince(read)` whether it differs from an earlier stamp |
| `ByteArray` | `Array with Byte` |

### FileInfo

`FileInfo` has read-only fields and a factory:

| Member | Returns | Description |
|--------|---------|-------------|
| `FileInfo.create(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime, accessedTime Timestamp, isDirectory bool, isReadOnly bool)` | `FileInfo` | The metadata of a file. |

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

| `FileAccessError` case | Thrown when |
|------------------------|-------------|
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

`alreadyExists` reports a name collision during exclusive creation or rename. `partialFileLeft` reports
that cleanup of a file the operation created failed. Every one of these enums has
`failure()`, which returns the cause as a `FileFailure` — `notFound`, `accessDenied`, `alreadyExists`, `busy`
or `failed` (`partialFileLeft` gives `failed`) — so one `match` handles the causes of any file operation.

| Member | Returns | Description |
|--------|---------|-------------|
| `FileAccessError.failure()`, `FileWriteError.failure()`, `FileRenameError.failure()`, `FileReplaceError.failure()` | `FileFailure` | The cause of the error as a `FileFailure`. |

```maxon
function main() returns ExitCode
	let dir = FilePath from "scratch"
	try Directory.createAll(dir) otherwise panic("cannot make {dir.path}")
	let notes = dir.join("notes.txt")
	try File.writeText(notes, content: "hello") otherwise panic("cannot write {notes.path}")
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

### FileGuarantee

`File.replace` creates a missing file or replaces an existing one. Pass a byte array or a slice, or use
`text.toByteArray()` for UTF-8 text. The call requires a guarantee. `File.writeText` and `File.writeBinary`
truncate the destination in place and can expose a partial write.

```maxon
enum FileGuarantee
	atomic
	durable
end 'FileGuarantee'
```

- `FileGuarantee.atomic` writes and closes a temporary file in the target directory, then renames it into place.
  A reader opening an existing path sees the whole old file or the whole new one. An open handle keeps reading
  the old file. A missing path stays absent until the rename succeeds.
- `FileGuarantee.durable` adds the platform's requests to persist the bytes and the directory entry. On Linux
  the order is file `fsync`, close, rename, then parent directory `fsync`. macOS uses `F_FULLFSYNC` for the file,
  falling back to `fsync` only on `ENOTSUP`. Windows uses `FlushFileBuffers`, close, then `MoveFileExW` with
  `MOVEFILE_REPLACE_EXISTING` and `MOVEFILE_WRITE_THROUGH`. A refused sync raises an error. A program can test
  this order but cannot verify survival of a power loss. That depends on the file system and storage device.

Use a stable, trusted parent directory on a local file system that supports atomic rename. Replacement changes
only the final directory entry. A final symbolic link is itself replaced. Its referent and other hard links
to the old file stay intact. A directory cannot be replaced. The new file has its own owner and access control
list. Windows uses the directory's inherited permissions and can refuse replacement of a read-only file or
a file held open without delete sharing. On Unix, directory permissions can allow replacement of a read-only file.
The compiler reports `E3104` for `File.replace` on `wasm32-wasi`.

The temporary name appends `.tmp-<pid>-<clock>-<attempt>` to the path. Creation is exclusive and retries
collisions up to 10,000 attempts. The name must fit the file system's limits. On Unix the temporary file is
private while written (mode 0600 subject to the umask). Before the rename it takes the old file's read, write
and execute bits, with set-user-ID, set-group-ID and sticky bits cleared. For a missing target or a symbolic link,
an empty, exclusively created sibling with the extra suffix `.mode` supplies the ordinary creation mode
(0666 subject to the umask) and is removed. This leaves the process's umask unchanged.

### FileReplaceError

| `FileReplaceError` case | State after the call |
|-------------------------|----------------------|
| `unwritten(refusal FileWriteError)` | Creation, writing, setting permissions, syncing the file, closing it or cleanup failed. The old target remains intact or the missing path stays absent. |
| `unrenamed(refusal FileRenameError)` | The rename failed. The old target remains intact or the missing path stays absent. |
| `publishedUnsynced` | The new content is in place and may not survive a loss of power. Opening, syncing or closing the parent directory failed after the rename. |

Match the error before retrying. `failure()` returns the underlying error's cause for the first two cases
and `FileFailure.failed` for `publishedUnsynced`.

The call closes and removes its own temporary files on failure. If removal fails,
`unwritten(FileWriteError.partialFileLeft)` reports the leftover. Cancellation before a green thread starts
prevents the write. A write already underway can finish, including the rename and cleanup. A panic or crash
can leave a temporary file for manual removal once the writer has stopped.

### FileFailure

```maxon
enum FileFailure
	notFound
	accessDenied
	alreadyExists
	busy
	failed
end 'FileFailure'
```

Why a file operation failed, whichever operation it was: every `File` error answers it through `failure()`.

### FileKind

```maxon
enum FileKind
	regular
	directory
	symbolicLink
	namedPipe
	socket
	device
	characterDevice
	irregular
end 'FileKind'
```

What kind of file a path names, as `File.mode` and `File.linkMode` read it: a regular file, a directory, a symbolic link (only
`linkMode` sees one, since `mode` follows it), a named pipe, a socket, a block device, a character device, or something none of these is
(a Windows mount point or reparse point of another tag).

### FilePermissions

```maxon fragment
union FilePermissions
	bits(value PermissionBits)
	notReported
end 'FilePermissions'
```

A file's permission bits where the system keeps them (Linux, macOS), and `notReported` where it has none (Windows, whose read-only attribute
is `FileInfo.isReadOnly`).

| Type | Definition |
|------|------------|
| `PermissionBits` | `int(0 to 4095)` — the twelve permission bits of a POSIX mode: read, write and execute for the owner, the group and others, with set-user-ID, set-group-ID and sticky above them (`0o7777`) |

### FileMode

The kind and the permissions of a file, as Go's `os.FileMode` holds them.

| Member | Returns | Description |
|--------|---------|-------------|
| `FileMode.make(kind FileKind, consumes permissions FilePermissions)` | `FileMode` | The mode of a kind and permissions. |
| `kind` | `FileKind` | What the path names. |
| `permissions` | `FilePermissions` | Its permission bits, where the system reports them. |
| `isExecutableByOwner()` | `bool` | Whether the owner may execute the file: `false` where the system reports no permission bits. |

### FileStamp

```maxon fragment
union FileStamp
	absent
	present(size FileSize, modifiedTime Timestamp, createdTime FileCreatedTime)
end 'FileStamp'
```

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileStamp.of(path FilePath)` | `FileStamp` | `FileAccessError` | Reads the stamp with `File.info`: a missing file or a directory is `absent`. |
| `exists()` | `bool` | — | Whether the stamp is `present`. |
| `changedSince(read FileStamp)` | `bool` | — | Whether the stamp differs from an earlier one: another size, modification time or creation time, or presence. |

### FileWriter

A file open for writing, linear as an open file is: `close()` and the `writeAll` functions consume it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileWriter.open(path FilePath, mode FilePermission = FilePermission.normal)` | `FileWriter` | `FileWriteError` | Create the file or truncate it, and open it for writing. |
| `FileWriter.openNew(path FilePath, mode FilePermission = FilePermission.normal)` | `FileWriter` | `FileWriteError` | Create a file exclusively with the requested mode. An existing file gives `alreadyExists` and stays intact. |
| `FileWriter.openAppend(path FilePath)` | `FileWriter` | `FileWriteError` | Open the file to append, made where it is not there: every write goes at its end, whatever else writes the file, as Go's `os.OpenFile(path, O_WRONLY\|O_CREATE\|O_APPEND, 0666)` opens it. |
| `write(mutates self, content ByteArray)` | — | `FileWriteError` | Write the bytes. |
| `writeAll(destructs self, content ByteArray)` | — | `FileWriteError` | Write the bytes and close the file, which is closed where the write fails too. |
| `writeAllText(destructs self, content String)` | — | `FileWriteError` | Write the text and close the file, as `writeAll` does. |
| `sync(mutates self)` | — | `FileWriteError` | Force the file's data to its device, as Go's `File.Sync` does; throws `failed` where the system refuses or fails it. |
| `close(destructs self)` | — | `FileWriteError` | Close the file. |

### FileLock

An advisory lock of the whole file at a path, held until `release()` or the end of the process. The file is made where it is not there and
never emptied or deleted. A lock keeps out the locks of other processes and of other `FileLock`s of the same file in this process; a program
that does not lock the file can still read and write it. It is taken as Go's `cmd/go/internal/lockedfile` takes one: `LockFileEx` of every
byte of the file on Windows, and `flock` on Linux and macOS. A lock is a value with one destructor, `release`, so every path that takes one
releases it or moves it on (E3919), and the system gives it up besides when the process ends however it ends.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `FileLock.acquire(path FilePath, kind FileLockKind)` | `FileLock` | `FileWriteError` | Take the lock, waiting while another holds one that keeps it out; the other green threads run meanwhile. |
| `FileLock.tryAcquire(path FilePath, kind FileLockKind)` | `FileLockAttempt` | `FileWriteError` | Take the lock if no other holds one that keeps it out, without waiting. |
| `FileLock.acquireAnnouncing(path FilePath, kind FileLockKind, line String, stream LogStream)` | `FileLock` | `FileWriteError` | Take the lock as `acquire` does; where another holds one, write `line` and a newline once to `stream` before waiting, so a caller that finds the lock free says nothing. |
| `release(destructs self)` | — | `FileWriteError` | Give the lock up and close the file. The lock is given up whether or not this throws. |

### FileLockKind

```maxon
enum FileLockKind
	exclusive
	shared
end 'FileLockKind'
```

Whether a lock keeps every other lock of the file out (`exclusive`), or only an exclusive one (`shared`).

### FileLockAttempt

```maxon fragment
union FileLockAttempt
	acquired(lock FileLock)
	heldByAnother
end 'FileLockAttempt'
```

What `FileLock.tryAcquire` found: the lock, or that another holds a lock that keeps it out.

## FilePath

`FilePath` is a filesystem path. On Linux and macOS `/` is the one separator and `\` is a byte of a name, which
construction, every method, `File` and `Directory` keep; on Windows both `\` and `/` separate, and construction writes
each as `\`. Construction accepts `file://` URLs, which are converted to paths with their percent escapes decoded
(`file:///tmp/a%20b` is `/tmp/a b`, and `%5C` is a `\`). It implements `Equatable`, `Hashable`
and `InitableFromStringLiteral`. Its text is the field `path`: it has no `toString` and is not interpolated, so
`"{p.path}"` writes it. Equality and hashing follow the host filesystem:
case-insensitive on Windows, byte-exact elsewhere. A path of any length is a valid `FilePath`, and on
Windows every `File` and `Directory` method takes it, and so does a `Subprocess` start of the program it names: the runtime resolves a relative path, or one of 248
units or more, with the operating system and hands it the extended form (`\\?\`, or `\\?\UNC\` for a
network path), so `.`, `..`, `/` and repeated separators name the same entry at every length. A path
already spelled `\\?\` or `\\.\` is passed as written.

### Construction

| Member | Returns | Description |
|--------|---------|-------------|
| `FilePath from "a/b.txt"` | `FilePath` | From a literal; an invalid path panics. |
| `FilePath.init(value String)` | `FilePath` | The literal initializer that `FilePath from "a/b.txt"` calls: `from`, which panics on a path it would refuse. |
| `FilePath.from(path String)` | `FilePath` | Throws `FilePathError.invalidCharacter` for a NUL on every host, and on Windows for any other control character or one of `< > " \| ? *` (the `?` of a leading `\\?\` is no such character), `notFileURL` for a URL whose scheme is other than `file`, or `malformedURL` for text holding `://` that `URL.parse` refuses. |
| `FilePath.empty()` | `FilePath` | The empty path. |
| `FilePath.separator()` | `String` | The host separator. |
| `FilePath.isSeparator(byte Byte)` | `bool` | Whether `byte` separates a path's names on this host: `/` on Linux and macOS, `\` or `/` on Windows. |
| `FilePath.rootLengthOf(spelling String)` | `BytePos` | How many leading bytes of `spelling` are its root: every leading `/` on Linux and macOS; on Windows `C:\`, a drive-relative `C:`, a UNC `\\server\share\`, a device path's `\\?\C:\`, `\\.\C:\` or `\\?\UNC\server\share\` (`/` for any `\`), or a leading `\`. |
| `FilePath.joinedSpelling(base String, name String)` | `String` | `name` joined onto `base`: an empty `base` gives `name` and `.` gives `./name`; the separators ending `base` after its root are dropped and one is written, and a `base` that is only a root that ends in a separator (or a drive-relative `C:`) is followed directly by `name`. On Windows each `/` of `name` is written as `\`. `name` is not cleaned and no `..` is folded. |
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

### PathResolveError

```maxon
enum PathResolveError implements Error
	notFound
	accessDenied
	failed
end 'PathResolveError'
```

### Example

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
| `Directory.list(path FilePath, endingIn String = "")` | `FilePathArray` | `DirectoryListError` | The entries of a directory whose names end in `endingIn`, each joined onto `path`; the default lists every entry. The names are compared byte for byte, case included, and an entry left out costs no allocation. Throws `notFound` for a directory that does not exist, `accessDenied` for one the process may not list, and `listFailed` for any other failure. |
| `Directory.exists(path FilePath)` | `bool` | — | True when `path` is an existing directory. |
| `Directory.isDirectory(path FilePath)` | `bool` | — | The same as `exists`. |
| `Directory.temporary()` | `FilePath` | `TemporaryDirectoryError` | The directory of temporary files, as Go's `os.TempDir` names it: on Windows what `GetTempPathW` gives, elsewhere `TMPDIR`, or `/tmp` where it is unset or empty. Throws `unnamed` where the system names none. |
| `Directory.createAll(path FilePath)` | — | `DirectoryCreateError` | Create the directory and any missing parents, as Go's `os.MkdirAll` does. A directory that is there already is no error, and neither is one that another creator makes while this call runs. Throws `notADirectory(path)` where an entry that is not a directory is at `path` or at a parent it runs through, and `createFailed(path)` where the system refuses a directory. The root and a relative path of one name have no parent to make. |
| `Directory.createTemporary(pattern String, parent FilePath = FilePath.empty())` | `FilePath` | `TemporaryDirectoryError` | Create a new directory in `parent` and answer its path, as Go's `os.MkdirTemp` does: the name is `pattern` with a part no other directory of `parent` has put at the last `*` of the pattern, or after it where there is none, a part of one width (its process id, clock reading and attempt zero-padded), so every name one pattern makes has one length, and the directory is made by one exclusive call, so two callers never get one. An empty `parent`, the default, is `Directory.temporary()`. Throws `badPattern` for a pattern with a path separator (`/`, and `\` on Windows), and `createFailed` where no directory can be made: a `parent` that is missing or is not a directory, a refusal of the system, or 10000 names all taken. |
| `Directory.delete(path FilePath)` | — | `DirectoryDeleteError` | Remove an empty directory. A directory that still holds an entry throws `notEmpty`. One that another process holds, on Windows as its working directory, throws `busy`. A file or a link at `path`, a dangling link included, throws `deleteFailed`; `notFound` means nothing is at `path`. |
| `Directory.afterRunWait` | `WaitDeadline` | — | A `public static let`: `WaitDeadline.within(2000)`, the bound for removing what a program has just run or been. `Directory.removeTree(path, waitForBusy: Directory.afterRunWait)` asks an entry refused as `busy` again until it goes or 2 seconds have passed, and any other reason an entry stays ends the wait at once, as `waitForBusy` documents below. On Windows a process's image stays busy to a delete for a moment after the process has ended, with no signal of its release, so removing the executable of a child that has just exited needs it; a POSIX host unlinks a file that is held open, so there it seldom does. |
| `Directory.removeTree(path FilePath, waitForBusy WaitDeadline = WaitDeadline.none)` | `FilePathArray` | — | Remove `path` and everything below it, and answer the entries that could not be removed; an empty answer means nothing is left, and a path that does not exist answers empty. A symbolic link or junction is removed as one entry, and what it points at stays as it was. A directory refused as `busy`, another process's working directory, is answered, and the entries under it are removed all the same. With `waitForBusy` `none`, the removal is one pass. With `within(timeoutMs)` (`WaitDeadline`, see [Subprocess](#subprocess)), an entry refused as `busy` — on Windows, a file a process holds open without sharing its deletion, or a directory that is a process's working directory — is asked again, at once and then after pauses that start at 1 ms and double up to 100 ms, and once the busy entries are gone the directories that stayed only for them are removed. Any other reason an entry stays ends the wait at once. The deadline covers the whole call, and the answer is what stays at return. A POSIX host unlinks a file that is held open, so there the wait seldom applies. |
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

### DirectoryCreateError

```maxon fragment
union DirectoryCreateError implements Error
	notADirectory(path FilePath)
	createFailed(path FilePath)
end 'DirectoryCreateError'
```

### TemporaryDirectoryError

```maxon
enum TemporaryDirectoryError implements Error
	unnamed
	badPattern
	createFailed
end 'TemporaryDirectoryError'
```

### DoublingPause

A pause that doubles at each take up to a longest one, the schedule of a wait that asks again: `Directory.removeTree` asks a busy entry
again after pauses that start at 1 ms and double up to 100 ms.

| Member | Returns | Description |
|--------|---------|-------------|
| `DoublingPause.from(firstMs DurationMs, longestMs DurationMs)` | `DoublingPause` | A pause whose first take is `firstMs`, or `longestMs` where that is shorter. |
| `take(mutates self)` | `DurationMs` | The pause to make now, and doubles the next one, capped at `longestMs`. |

### BusyWait

A bounded wait for a file that another program holds for a moment, as a virus scanner or an indexer holds a file just written
on Windows: the system refuses it as `busy`, and the same call a moment later is not. A caller asks again while `paused` says
there was time for a pause and gives up when it says there was not. The pauses are those of a `DoublingPause`, 1 ms doubling
to 100 ms, and the wait ends once it has lasted its bound, counted as the longer of the time that has passed and the pauses
taken, so that a wait whose pauser does not sleep ends as one that does. `Directory.removeTree(waitForBusy:)`, the build
cache's reads and the placing of a build's output wait this way.

| Member | Returns | Description |
|--------|---------|-------------|
| `BusyWait.within(boundMs DurationMs)` | `BusyWait` | A wait of at most `boundMs`, begun now. |
| `BusyWait.momentary()` | `BusyWait` | A wait of 2 seconds, the bound every caller takes for a file that is busy for a moment. |
| `paused(mutates self, pausing BusyPauser = sleepsFor)` | `bool` | Whether the wait had time for another pause; `pausing` has been called with it then, and the pause is cut to what is left of the bound. |
| `renameWhileBusy(from FilePath, to FilePath, pausing BusyPauser = sleepsFor)` | — | `File.rename`, asked again while it is refused as `busy` for as long as a `BusyWait.momentary()` has time. Throws the `FileRenameError` of any other refusal at once, and that of a refusal still `busy` once the wait is over. |
| `renameNewWhileBusy(from FilePath, to FilePath, pausing BusyPauser = sleepsFor)` | — | `File.renameNew`, asked again as `renameWhileBusy` asks. |
| `deleteWhileBusy(path FilePath, pausing BusyPauser = sleepsFor)` | — | `File.delete`, asked again as `renameWhileBusy` asks. A file that a running program has mapped as its image is `busy` for as long as the program runs, so a caller whose file may be one asks once. |
| `sleepsFor(pauseMs DurationMs)` | — | Sleeps for `pauseMs`, the default `BusyPauser` of every wait. |

| Type | Definition |
|------|------------|
| `BusyPauser` | `function(DurationMs)` — how a wait passes a pause: `sleepsFor`, or a test's own, which sees each pause and may act at it |

### Paths with a NUL byte

On every target a path holding a NUL byte is a missing directory: `Directory.createAll` throws `createFailed`, and the
other methods answer as they do for a directory that is not there.

### Example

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
the life of the program so that each read can use the bytes already buffered. On Windows a console's input
is read as UTF-8 whatever its code page. Ctrl-Z at the start of a line ends input. Within a line it is data,
even when it is the first character of a read.

On Linux and macOS a program can inherit a nonblocking standard stream. A read waits for data or the end
of input. A write to standard output or error waits for room and continues with the remaining bytes after
a partial write. The stream keeps its inherited flags.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Console.stdin()` | `StdinReader` | — | A reader over standard input with nothing buffered. Its source is a `StdinSource`, whose `readSome(most ReadCapacity)` reads up to `most` bytes of standard input, an empty array at its end. |
| `Console.stdoutWantsColor()` | `bool` | — | True for a character device when `NO_COLOR` is unset and `TERM` differs from `dumb` (compared case-insensitively). On a Windows console the call also enables processed output and virtual terminal processing, returning `false` if that fails. Always `false` on `wasm32-wasi`. |

An ordinary file or pipe gives `false`. The Windows `NUL` device and Unix `/dev/null` count as character devices.
Setting `NO_COLOR` to any value, including an empty string, turns automatic colour off. A program that writes
an escape character directly to a Windows console also asks the console to process ANSI escapes.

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

### ByteSource

```maxon fragment
interface ByteSource
	function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
end 'ByteSource'

type StreamReader uses Source where Source implements ByteSource
```

A source's `readSome` answers between one and `most` bytes, parking the calling green thread until one
arrives, and an empty array only at the end of the stream.

| Requirement | Returns | Throws | Description |
|-------------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes, parking until one arrives; empty only at the end of the stream. |

### StreamReader

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `source` | `Source` | — | The public field that holds the source, for its own operations. |
| `StreamReader.over(source Source)` | `StreamReader` | — | A reader over `source` with nothing buffered. |
| `readLine()` | `LineOrEnd` | `StreamError` | `line(text)` without its LF or a CR before it, however long, a last line with no LF included; `ended` at the end of the stream. |
| `readLineWithin(cap LineCap)` | `LineRead` | `StreamError` | `line(text)` and `ended` as `readLine`; `pastTheCap` when no LF arrives within `cap` bytes. |
| `readUntil(delimiter String, cap LineCap)` | `LineRead` | `StreamError` | The text up to `delimiter`, nothing stripped; the delimiter is consumed. `ended` when the stream ends before a delimiter, and `pastTheCap` as `readLineWithin`. |
| `readBytes(count BytePos)` | `ByteArray` | `StreamError` | Exactly `count` bytes, fewer only at the end of the stream. |
| `readToEnd()` | `ByteArray` | `StreamError` | Every byte left. |
| `unreadBytes()` | `BytePos` | — | The bytes read from the source and not yet handed out. |
| `readContentLengthFrame()` | `String` | `FrameError` | One message framed by `Content-Length` headers, as the Language Server Protocol and the Debug Adapter Protocol frame theirs: its header block (field lines up to an empty line), then exactly as many bytes of body as the header announces, which the call returns as text. See below. |

`pastTheCap` consumes nothing: the bytes stay buffered and the next read sees them.

| Constant | Type | Description |
|----------|------|-------------|
| `StreamMessageCap` | `LineCap` | 64 MiB, the cap for a line that carries a whole protocol message. |

### LineOrEnd

```maxon
union LineOrEnd
	line(text String)
	ended
end 'LineOrEnd'
```

### LineRead

```maxon
union LineRead
	line(text String)
	ended
	pastTheCap
end 'LineRead'
```

### StreamError

```maxon
union StreamError implements Error
	timedOut
	closed
	failed(reason String)
	secure(error TlsError)
	outputHeld(reason String)
end 'StreamError'
```

| `StreamError` case | Meaning |
|--------------------|---------|
| `timedOut` | A read deadline set on the source passed |
| `closed` | The source was closed: a `TlsStream` after `close()`, or a child released while its reader was out |
| `failed(reason)` | The read failed, for `reason` |
| `secure(error)` | The TLS session failed, its handshake included, with its `TlsError`: `truncated` for a connection that ended without a close_notify |
| `outputHeld(reason)` | A streaming child's output pipe: the run's deadline came after the child had exited, while a process other than it still held the pipe's write end (`StreamingSubprocess.endAtDeadline`). The read gave every byte the pipe held first. `reason` is `HeldStreams.heldReason()`'s wording for the stream |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line. |

### Content-Length framing

`readContentLengthFrame()` reads header lines, each of at most 8192 bytes and the block of at most
64 KiB, until the empty line. A header name is read without regard to case; the `Content-Length` field's value is a run of decimal
digits between any spaces and tabs, no larger than `StreamMessageCap`, and a message that repeats the field is well formed only
if every copy gives the same count. Any other header is ignored. The body is the next `Content-Length` bytes. The functions
below write the same framing.

| Function | Returns | Description |
|----------|---------|-------------|
| `contentLengthFrame(body String)` | `String` | `Content-Length: <the byte length of body>`, a CR LF, an empty line, and `body`. |
| `writeContentLengthFrame(body String)` | — | Writes `contentLengthFrame(body)` to standard output. |
| `writeLineFrame(body String)` | — | Writes `body` and a line feed to standard output in one write: the framing of a protocol that sends one message per line, as the Model Context Protocol does on standard input and output. Panics when `body` holds a line feed. |

### FrameError

`readContentLengthFrame()` throws a `FrameError`:

```maxon fragment
union FrameError implements Error
	ended
	malformed(detail String)
end 'FrameError'
```

| `FrameError` case | Meaning |
|-------------------|---------|
| `ended` | The stream ended before the message's headers did |
| `malformed(detail)` | The header block ran past its limits, a field line is not `name: value` or is folded, there is no `Content-Length`, its value is not a byte count or is past `StreamMessageCap`, two copies of it differ, a read failed, or the stream ended before the body did; `detail` says which |

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders either case as one line. |

### Sources and their readers

| Source | Reader | From |
|--------|--------|------|
| `ChildOutput` | `ChildOutputReader` | `StreamingSubprocess.takeStdout()`, `takeStderr()` ([StreamingSubprocess](#streamingsubprocess)) |
| `FileSource` | `FileStreamReader` | `File.openRead(path)` ([File](#file)) |
| `TcpClient` | `StreamReader with TcpClient` | `StreamReader.over(client)` ([TcpClient](/docs/stdlib/network/#tcpclient)) |
| `TlsStream` | `StreamReader with TlsStream` | `StreamReader.over(stream)` ([TlsStream](/docs/stdlib/network/#tlsstream)) |
| `StdinSource` | `StdinReader` | `Console.stdin()` ([Console](#console)) |

Each source's `readSome(most ReadCapacity)` is public. A `TcpClient` and
a `TlsStream` are noncopyable, so `StreamReader.over` moves one into the reader, and the program sends through
`reader.source`.

| Type | Definition |
|------|------------|
| `FileStreamReader` | `StreamReader with FileSource` — what `File.openRead` gives |
| `StdinReader` | `StreamReader with StdinSource` — what `Console.stdin()` gives |

### FileSource

The `ByteSource` of an open file.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of the file, an empty array at its end; a read that fails throws `StreamError.failed`. |
| `close(destructs self)` | — | `FileAccessError` | Closes the file. |

### StdinSource

Standard input as a `ByteSource`; `Console.stdin()` reads it through a `StreamReader`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `readSome(mutates self, most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes of standard input, an empty array at its end. |

### Example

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

For the full argument list, see [`CommandLine.args()`](/docs/stdlib/builtins/#commandline).

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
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

#### Logger

| `Logger` member | Returns | Description |
|-----------------|---------|-------------|
| `Logger.console(level LogLevel, stream LogStream, format LogLineFormat, options LogOptions)` | `Logger` | A logger that writes to a standard stream. The defaults are `LogLevel.info`, `LogStream.standardOutput`, `LogLineFormat.text` and `LogOptions.standard()`. |
| `Logger.file(path FilePath, level LogLevel, format LogLineFormat, options LogOptions)` | `Logger` | A logger that appends to a file, made where it is not there. Throws `FileWriteError` where the open fails. The file stays open for the life of the process, one descriptor and one lock for every logger of it. |
| `trace(lazy message String, lazy attrs LogAttrs, file String, line SourceLineNumber)`, `debug`, `info`, `warn`, `error` | — | Log `message` at that level. |
| `log(level LogLevel, lazy message String, lazy attrs LogAttrs, file String, line SourceLineNumber)` | — | Log at any level, a custom one included. |
| `enabled(level LogLevel)` | `bool` | True when this logger writes `level`: a guard for work that only a record needs. |
| `droppedRecords()` | `Count` | How many records the sinks of this logger dropped, by any logger: a failed write, one after the root's end, or one that a writer made to its own sink. |

A lazy argument holds no `try`, `await` or closure (E3984) and moves nothing of the caller's (E3983), so a `String` put in an
attribute is copied: `LogAttr.string("path", value: path.clone())`. Bind a value that needs a `try` before the call, or
guard the work with `if log.enabled(LogLevel.debug)`. A function with a lazy parameter meets no requirement (E3988), so a
program passes the `Logger` itself and does not put it behind an interface of its own.

### Levels

A `LogLevel` is a rank; a record is written when its rank is at or above the logger's floor.

#### LogLevel

| `LogLevel` member | Returns | Description |
|-------------------|---------|-------------|
| `LogLevel.trace`, `LogLevel.debug`, `LogLevel.info`, `LogLevel.warn`, `LogLevel.error` | `LogLevel` | Ranks -8, -4, 0, 4 and 8. |
| `LogLevel.create(rank LogRank)` | `LogLevel` | A custom level, named relative to a standard level near it: rank 2 prints `INFO+2`, rank -6 `DEBUG-2`, rank 12 `ERROR+4`. |
| `LogLevel.named(name String, rank LogRank)` | `LogLevel` | A custom level that prints `name`. |
| `rank` | `LogRank` | The rank. |
| `name()` | `String` | The printed name. |

#### LogLevels

`LogLevels` is the immutable value of a sink's floor with its overrides by level group. The most specific group wins: an override for
`db.pool`, else `db`, else the minimum.

| `LogLevels` member | Returns | Description |
|--------------------|---------|-------------|
| `LogLevels.minimum(level LogLevel)` | `LogLevels` | Levels with the floor `level` and no override. |
| `level()` | `LogLevel` | The floor. |
| `groupLevel(group String)` | `LogLevel` | The floor of the group: its override where it has one, else the floor. |
| `enables(level LogLevel)` | `bool` | True when `level` is at or above the floor. |
| `withLevel(level LogLevel)` | `LogLevels` | A copy with another floor. |
| `withGroupLevel(group String, level LogLevel)` | `LogLevels` | A copy with an override for the group. |
| `withoutGroupLevel(group String)` | `LogLevels` | A copy without the group's override. |

### Attributes

#### LogAttr

| Member | Returns | Description |
|--------|---------|-------------|
| `LogAttr.string(key String, value String)` | `LogAttr` | A text attribute. |
| `LogAttr.count(key String, value Count)` | `LogAttr` | A count attribute. |
| `LogAttr.int(key String, value LogInteger)` | `LogAttr` | An integer attribute. |
| `LogAttr.float(key String, value LogReal)` | `LogAttr` | A float attribute, printed in its shortest round-trip form. |
| `LogAttr.bool(key String, value bool)` | `LogAttr` | A boolean attribute. |
| `LogAttr.group(name String, attrs LogAttrs)` | `LogAttr` | `attrs` nested under `name`: `req.method` in text, `"req":{"method":…}` in JSON. |

| Type | Definition |
|------|------------|
| `LogAttrs` | `Array with LogAttr`, written as an array literal at the call |

There is no `LogField`, `LogValue` or frozen record.

### Loggers

A `Logger` carries its own copy of its floor, and attributes and a group to every record it writes.

| `Logger` member | Returns | Description |
|-----------------|---------|-------------|
| `withAttrs(attrs LogAttrs)` | `Logger` | A logger that adds `attrs` before each record's own, under the logger's current group. |
| `withGroup(name String)` | `Logger` | A logger whose later attributes are nested under `name`. It nests attributes only; level groups are the root's. |
| `level()` | `LogLevel` | The floor. |
| `setLevel(level LogLevel)` | — | Change this logger's floor, never below its group's least, so an admitted call always has a sink. |
| `withLevel(level LogLevel)` | `Logger` | A copy of this logger with another floor. |
| `applyLevels(table frozen with LogLevelTable)` | — | Take a level table that the logger's root sent, copying its group's least floor as the logger's own; a table of another root is ignored. |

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

#### LogRoot

| `LogRoot` member | Returns | Throws | Description |
|------------------|---------|--------|-------------|
| `LogRoot.create()` | `LogRoot` | — | A root with no sink. |
| `addConsole(name String, stream LogStream, level LogLevel, format LogFormat)` | — | `LogError` | A sink that writes to a standard stream. |
| `addFile(name String, path FilePath, level LogLevel, format LogFormat)` | — | `LogError` | A sink that appends to a file; `openFailed` when it cannot open. |
| `addWriter(name String, consumes writer LogWriter, level LogLevel, format LogFormat)` | — | `LogError` | A sink over a writer of the program's own. |
| `logger(group String = "")` | `Logger` | — | A logger of a level group, whose floor is the least of its sinks' floors for the group. |
| `setLevel(sink String, level LogLevel)` | — | `LogError` | Change a sink's floor. |
| `setGroupLevel(sink String, group String, level LogLevel)` | — | `LogError` | Give a level group its own floor on a sink. |
| `clearGroupLevel(sink String, group String)` | — | `LogError` | Return a group to the sink's floor. |
| `subscribe(listener LogLevelListener.handle)` | — | — | Send each later level change to a service. |
| `dropped(sink String)` | `Count` | `LogError` | What a sink dropped: a failed write, or a write after `end`. |
| `end(destructs self)` | `Count` | `LogEndError` | Ends the root and gives how many sinks it ended. The console sinks are not ended, since the streams are the process's. Every sink is ended even where one fails, and the first failure is `closeFailed(sink)`. |

`Logger.console` writes to standard output by default.

### Log errors

#### LogError

```maxon fragment
union LogError implements Error
	noSuchSink(name String)
	duplicateSink(name String)
	openFailed(name String, cause FileWriteError)
end 'LogError'
```

A root refuses a call with a sink name it does not have, one it already has, or a file it could not open.

#### LogEndError

```maxon fragment
union LogEndError implements Error
	closeFailed(sink String)
end 'LogEndError'
```

`closeFailed` names the first sink whose close the system reported an error for; every sink is closed all the same.

### Formats and options

#### LogStream

```maxon
enum LogStream
	standardOutput
	standardError
end 'LogStream'
```

The standard stream a console sink writes to.

#### LogLineFormat

```maxon
enum LogLineFormat
	text
	json
end 'LogLineFormat'
```

The line format of `Logger.console` and `Logger.file`.

#### LogFormat

```maxon fragment
union LogFormat
	text(options LogOptions)
	json(options LogOptions)
	custom(formatter LogFormatter)
end 'LogFormat'
```

A sink writes a record as a line of `key=value` pairs, as a JSON object per line, or as a program's own formatter writes it.

#### LogOptions

| `LogOptions` member | Returns | Description |
|---------------------|---------|-------------|
| `LogOptions.create(addTime bool = true, addSource bool = false)` | `LogOptions` | Options that say whether a line carries its time (RFC 3339, UTC, to the millisecond in text and the nanosecond in JSON) and its `file:line`. |
| `LogOptions.standard()` | `LogOptions` | The time on and the source off. |
| `addTime`, `addSource` | `bool` | Whether a line carries its time, and whether it carries the `file:line` that logged it. |

### Changing levels at run time

No word is shared between threads: each logger carries its own copy of its floor, and a change reaches it by a new logger or
by a message. A root's change makes a new frozen `LogLevelTable` and sends it to each service that subscribed. A service
implements `LogLevelListener`, which hands the table to its
logger's `applyLevels`; declare that message `@policy Latest`, so only the newest table is handled. A service that has stopped
is dropped at the first send it fails. A service that did not subscribe, or code that holds a logger and is given no new one,
keeps the floor it had.

#### LogLevelTable

| Type | Definition |
|------|------------|
| `LogLevelTable` | The levels of one root's sinks at one change, frozen and shared by every logger made from it then; it has no members of its own that a program calls |

#### LogLevelListener

```maxon fragment
interface LogLevelListener
	function setLogLevels(mutates self, levels frozen with LogLevelTable)
end 'LogLevelListener'
```

| Requirement | Description |
|-------------|-------------|
| `setLogLevels(mutates self, levels frozen with LogLevelTable)` | Receives the root's new table, which the service hands to its logger's `applyLevels`. |

### Formats and writers of your own

`LogFormatter` and `LogWriter` require `service`, since they run on whatever thread logs. A writer is moved into its
sink and called under the sink's lock, one record whole at a time, so it keeps its state with no lock of its own. It must be
droppable to be an interface value, so an open file is no writer: `addFile` is the file sink.

#### LogFormatter

```maxon fragment
interface LogFormatter extends Copyable requires service
	function format(record LogRecord, mutates into ByteArray)
	function formatBound(attrs LogAttrs, group String, mutates into ByteArray)
end 'LogFormatter'
```

| Requirement | Description |
|-------------|-------------|
| `format(record LogRecord, mutates into ByteArray)` | Writes a whole record, which holds the bytes of `formatBound` as `bound`. |
| `formatBound(attrs LogAttrs, group String, mutates into ByteArray)` | Writes the attributes that `Logger.withAttrs` binds, once, at that call, under the dotted group path that `withGroup` has named so far. |

#### LogWriter

```maxon fragment
interface LogWriter requires service
	function write(mutates self, bytes ByteArray)
	function finish(consumes self)
end 'LogWriter'
```

| Requirement | Description |
|-------------|-------------|
| `write(mutates self, bytes ByteArray)` | Takes one record whole, called under the sink's lock. |
| `finish(consumes self)` | Takes the writer back when `LogRoot.end` ends its sink. |

#### LogRecord

A custom formatter is lent a `LogRecord`: a record as the logger made it.

| `LogRecord` member | Type | Description |
|--------------------|------|-------------|
| `time` | `UnixNanos` | When the record was made. |
| `level` | `LogLevel` | Its level. |
| `message` | `String` | Its message. |
| `attrs` | `LogAttrs` | Its own attributes. |
| `bound` | `ByteArray` | The bytes of the logger's bound attributes as the formatter wrote them. |
| `group` | `String` | The group path that the bound and the record's attributes sit under. |
| `file` | `String` | The file that logged it. |
| `line` | `SourceLineNumber` | The line that logged it. |

## Process

`Process` describes the running program. To start other programs see [Subprocess](#subprocess).

### ExitCode

`ExitCode` is the return type of `main`: `int(0 to u32.max)` on Windows and `int(0 to 255)` on Linux, macOS
and WASI, matching what each platform can report. Each target checks a value going into `ExitCode` against its
own range, and a computed value not proven inside it is converted with `try code as ExitCode otherwise …`,
which builds on every target; a value of `ExitCode` is taken to lie anywhere in `0` to `u32.max`.

### Members

See [`Process.id()` and `Process.environmentVariable(name)`](/docs/stdlib/builtins/#process). Windows matches
environment names without regard to case (`Path` matches `PATH`). Other systems match them exactly.
A name containing a NUL raises `ProcessIntrospectionError.variableUnset`, as does a name containing `=`
on Linux and macOS.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.executablePath()` | `FilePath` | `ProcessIntrospectionError.pathUnavailable` | Absolute path of the running executable. |
| `Process.namespace()` | `String` | — | The pid space this process belongs to: on Linux the machine's identity (`/etc/machine-id`, else `/var/lib/dbus/machine-id`, else the kernel's boot id, the one part a reboot changes), `/` and the `/proc/self/ns/pid` link target; the platform UUID (`gethostuuid`) on macOS, in upper case, such as `C5F6D0B2-6A3E-4F0C-9D1B-2E7A8B4C1D3F`; the machine's `MachineGuid` on Windows. Two processes may probe each other's ids when their namespaces are equal: both draw ids from one space on one machine, and on Linux, macOS and Windows, where a reboot keeps the name, an id may name a later process that reused it, after a reboot as within one boot. `""` when the host withholds it: the process may then judge no id it read from elsewhere. |
| `Process.hostname()` | `String` | `HostnameError.unavailable` | The name of the machine, in UTF-8, as Go's `os.Hostname` gives it: `uname`'s nodename on Linux, or the first read of `/proc/sys/kernel/hostname` where that is empty or 64 bytes or more, `kern.hostname` on macOS, and the physical DNS host name on Windows. Throws `unavailable` where the host gives none. |
| `Process.endDescendants()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.unfinished`, `.survived(pid)` | End every process descended from this one that is still running, detached ones included, wait until each has ended, and answer them; a descendant that has already ended is left out, and so is a Linux run's reaper: that of a run of this program is left, and any other is ended with the rest. On Windows the system's console host (`conhost.exe`) of a descendant's console is ended with it and not answered: no process started it. On macOS, which keeps no record of a process's descendants past its parent's end, a descendant is a live member of a process group this process holds (a group that a child it started leads, held while the child is unreaped, a zombie too, as a run's anchor is, [MxSubprocessError](#mxsubprocesserror)), so a member of a run whose anchor another process ended is still found, so a process this one started is found, and so is what a child starts in its group whatever became of its parent; a process that leaves its group (a detach) is found while this process is its parent, and not once its parent has ended; the child of another Maxon program's run is in the group of that run's anchor, which this process does not hold, so it is never answered, and the anchor ends it when that program ends, which an end that kills the program waits for. Throws `unlisted` when the host cannot list every descendant, `unfinished` when its bound passes before it is done with none it found still running (a start of this process still on its way, or the tree still changing), and `survived` with the id of the first that has not ended five seconds after its kill; the bound is five seconds to the first kill and five more from it, which no later kill extends; each way it has ended every other descendant it found. Panics when the answer needs more than 64 KiB, which it reports after ending them all. An end takes its last look only when no start of this process is on its way, so the child of a start that has begun is ended too. `maxon test` and `spec-test` call it at the end of each test and case (see [Processes a test leaves](/docs/cli/)). A program that calls it tracks its descendants from startup, so the first call also finds the processes started before it. |
| `Process.endDescendantsForExit()` | `DescendantProcessArray` | `DescendantsEndError.unlisted`, `.unfinished`, `.survived(pid)` | The end of the descendants that a process makes as it is about to exit, which answers and throws as `Process.endDescendants()` does: it first closes the process to new starts, so that every start after it waits until the process exits and never begins, then waits until no start is on its way, so that every child already started is found, and ends them all within the bound of `Process.endDescendants()`. A `maxon` command given `--exit-on-stdin-eof` makes it when its standard input ends (see [CLI_REFERENCE](/docs/cli/)). |
| `Process.setPriority(level ProcessPriority)` | — | `ProcessPriorityError.notPermitted`, `.refused`, `.unsettled`, `.unexplained` | Set this process's scheduling priority, for every thread it has and the threads and processes it starts afterwards, to `idle`, `background`, `normal` or `high`: on Windows the priority classes IDLE, BELOW_NORMAL, NORMAL and ABOVE_NORMAL, on Linux and macOS the nice values 19, 10, 0 and -10. A level above the process's own needs privilege on Linux and macOS (`notPermitted`), `refused` is any other refusal, and `unsettled` is Linux's where threads kept starting while each was set, and `unexplained` an answer of the runtime that is none of these; nothing is substituted for a refused level. Not run by the interpreter. |
| `Process.priority()` | `PriorityReading` | — | This process's scheduling priority: `level(priority)` where the host's value is one of the levels, or `other(raw)` with the host's raw value (a priority class, or a nice value). Not run by the interpreter. |
| `Process.setEnvironmentVariable(name String, value String)` | — | `ProcessEnvironmentError.invalidName`, `.invalidValue`, `.changeFailed` | Set a variable of this process's own environment, as Go's `os.Setenv` does: every later `environmentVariable` and `currentEnvironmentEntries` gives the value, and so does every child started with `Environment.inherit` or `inheritUpdating`. A variable set before is replaced in place, a new one is added last. A name that is empty or holds `=` or a NUL is `invalidName`, a value with a NUL `invalidValue`; `changeFailed` is the host's refusal (Windows, for a value past 32,767 characters). Safe beside readers on other threads. The interpreter changes the run's own table of variables, never its process's. |
| `Process.removeEnvironmentVariable(name String)` | — | `ProcessEnvironmentError.invalidName`, `.changeFailed` | Remove a variable from this process's own environment, as Go's `os.Unsetenv` does; every later read, and every child that inherits the environment, finds it unset. Removing a variable that is not set changes nothing and does not throw. The interpreter changes the run's own table of variables, never its process's. |
| `Process.currentEnvironmentEntries()` | `StringArray` | `ProcessIntrospectionError.environmentUnreadable` | Every `NAME=VALUE` entry, in the order the OS reports them. Throws when the OS fails to hand the environment over. |
| `Process.envEntryName(entry String)` | `String` | — | The text before the first `=` (searching from the second byte, so Windows' `=C:=C:\dir` entries keep their name). |
| `Process.envEntryValue(entry String)` | `String` | — | The text after that `=`, or `""`. |
| `Process.envNameKey(name String)` | `String` | — | The key a variable name is compared by: lower-cased on Windows, `name` as given elsewhere. Two names with equal keys are one variable. |
| `EnvNameValueSeparator` | `Byte` | — | The separator byte, `=` (61). |

### ProcessIntrospectionError

```maxon
enum ProcessIntrospectionError implements Error
	pathUnavailable
	variableUnset
	environmentUnreadable
end 'ProcessIntrospectionError'
```

### ProcessEnvironmentError

```maxon
enum ProcessEnvironmentError implements Error
	invalidName
	invalidValue
	changeFailed
end 'ProcessEnvironmentError'
```

### ProcessPriority

```maxon
enum ProcessPriority
	idle
	background
	normal
	high
end 'ProcessPriority'
```

`idle` is below everything else, `background` below the programs a user runs, `normal` theirs, and `high` above them.

### ProcessPriorityError

```maxon
enum ProcessPriorityError implements Error
	notPermitted
	refused
	unsettled
	unexplained
end 'ProcessPriorityError'
```

### PriorityReading

```maxon fragment
union PriorityReading
	level(priority ProcessPriority)
	other(raw FullRangeInt)
end 'PriorityReading'
```

`level` is the host's value where it is one of the levels of `ProcessPriority`; `other` carries the host's raw value (a Windows priority class,
or a nice value on Linux and macOS) that no level is.

### HostnameError

```maxon
enum HostnameError implements Error
	unavailable
end 'HostnameError'
```

### Example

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

### DescendantProcess

`DescendantProcess` is one process `Process.endDescendants()` ended.

| Member | Returns | Description |
|--------|---------|-------------|
| `DescendantProcess.create(pid Pid, name String)` | `DescendantProcess` | A description of an ended process. |
| `pid` | `Pid` | The process's id. |
| `name` | `String` | The name the host gives its executable, with every byte outside printable ASCII shown as `?`. |

| Type | Definition |
|------|------------|
| `DescendantProcessArray` | `Array with DescendantProcess` — what `Process.endDescendants()` answers |

### DescendantsEndError

```maxon
union DescendantsEndError implements Error
	unlisted
	unfinished
	survived(pid Pid)
end 'DescendantsEndError'
```

| Method | Returns | Description |
|--------|---------|-------------|
| `text()` | `String` | What the failure says, for a message: its case, and for `survived` the id of the process that ran on with the name the host lists it by at the moment of the call (the id alone where the host lists no such process). An interpolation of the error writes the case alone, since it writes a union itself. |

## Subprocess

`MxSubprocess` starts child processes. `MxSubprocess.run` waits for the child and collects its output;
`Configuration` gives full control; `StreamingSubprocess` keeps the child's pipes open for line-by-line
conversation. A spawn from a green thread parks that green thread, so others keep running.

A run that collects a child's output takes a finite deadline, a `WaitDeadlineMs` of at least one millisecond that is
required, never defaulted: `MxSubprocess.run`, `Configuration.create`, the built-in `Subprocess.run` and `runInDirectory` and
`runChildFedAfterLine` each name it, and a child still running when it passes has its whole process tree ended and the run
throws `timeout`. A child meant to live long (a server driven over its standard input and output, a watcher, a program under
a debugger) is no collecting run: `StreamingSubprocess` holds it as a process handle that waits for it with no deadline
unless `wait` is given one, and `runDetached` starts it outside the program's tree. `maxon run` and `maxon monitor` run the
program they are given as such a handle, with no deadline.

The library's three types of this page that the compiler also builds in carry the prefix `Mx` (`MxSubprocess`,
`MxCollectedOutput` and `MxSubprocessError`), because the compiler builds in types of its own named `Subprocess`,
`CollectedOutput` and `SubprocessError`, which take no `Configuration` or `workingDirectory:`. A program that runs a child names
the `Mx` types, except where a call takes a built-in. `WaitDeadline` is the built-in's alone (`none` or `within(timeoutMs)`),
which `StreamingSubprocess.wait`, `ProcessHandle.waitExit`, `Directory.removeTree` and `Directory.removeContents` take.
[Executable](#executable) is the library's alone, and the built-in `Subprocess.run` and `runInDirectory` take it too.

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let result = try MxSubprocess.run(Executable.name("git"), arguments: args, deadline: 60000) otherwise (e) 'failed'
		print("could not run git: {e.displayReason()}\n")
		return 1
	end 'failed'
	print("{result.succeeded()} {result.exitCode()} {result.stdout.startsWith("git version")}\n")
	return 0
end 'main'
```

With `git` on `PATH`, it prints `true 0 true`.

The built-in `Subprocess` runs a child with no `Configuration`, collects what it writes to standard output and error into the
built-in `CollectedOutput`, and throws the built-in `SubprocessError`. Its case `outputHeld` (which carries nothing, as `timeout`
carries nothing there) is a run whose deadline came after its child had exited, while a process other than it still held its standard
output or error: after the exit the run waits for its output's end until its deadline, as Go's `exec.Cmd.Wait` does; the fix is
to wait for that process before the child exits, or to redirect the output of a process that is meant to outlive it
([MxSubprocessError](#mxsubprocesserror)).

| Method | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Subprocess.run(executable Executable, arguments StringArray, deadline WaitDeadlineMs)` | `CollectedOutput` | `SubprocessError` | Run `executable arguments...` in this process's working directory, and wait for it, terminating a child still running when `deadline` passes and then throwing `timeout`. A cancel of the coroutine that runs it ends the wait with `ioFailed` and leaves the child running. |
| `Subprocess.runInDirectory(executable Executable, arguments StringArray, directory FilePath, deadline WaitDeadlineMs)` | `CollectedOutput` | `SubprocessError` | `run`, with the child started in `directory`, relative to this process's working directory. |

### The terminal

A child that a run starts can have the terminal of the program that starts it: it then reads what is typed as a program that a
shell started does, and a key such as Ctrl-C reaches it and the program both. Which child has it is the host's:

- **Linux:** the child is in the program's process group, as Go's `os/exec` leaves it. It reads the terminal whenever the
  program may, from its standard input or from a `/dev/tty` that it opens, and the signals of the terminal's keys (Ctrl-C,
  Ctrl-\, Ctrl-Z) reach both. A signal that either sends to its own group, as a shell's `kill 0` does, reaches both too.
- **macOS:** the run's tree is a process group of its own, so the terminal is lent to it, for a child whose standard input is
  the program's terminal (`InputSource.inherit` or `StreamingInput.inherit`, where the program's own is the terminal). The
  keys' signals reach the child and are passed on to the program's job, and Ctrl-Z and `fg` stop and resume both. The program
  has the terminal back once the child has ended. A program in a background job lends it once the job comes to the front. Of
  several such children at once, one has the terminal at a time: another that reads it waits for that one to end, and a key
  reaches the program and the child that has it, not the others. A child with any other standard input (a `Configuration`'s
  default, `none`, is one) is lent nothing, and no key reaches it.
- **Windows:** a child shares the program's console, and Ctrl-C at it reaches the child. One with a console of its own
  (`windowsHideWindow`, a detached child, a child of a program that has no console) does not get it, and neither does one in a
  process group of its own (`windowsCreateNewProcessGroup`).

Ctrl-C ends a program that does not watch `interrupt`, and the trees of its runs end with it. A program whose child is to
finish by itself after Ctrl-C watches `interrupt` ([`InterruptWatch`](/docs/stdlib/interrupts/#interruptwatch)) until the child has ended, and, where
macOS lent that child no terminal, sends it the signal itself (`signal(Signal.interrupt)`).

**A child that is to be spared the terminal's signals** is started with [`runDetached()`](#mxsubprocess): it leads a session of
its own on Linux and macOS, and has a console of its own on Windows. It is then outside the program's tree too: no run collects
its output or holds it to a deadline, and it outlives the program.

On Linux, as in Go, a child that puts a group of its own in front of the terminal, as an interactive shell does, and is killed
leaves the terminal with that group: the program's next read of the terminal reads the end of input, or stops its job under a
shell.

On macOS, where the terminal is lent:

- A child whose standard input is not the terminal, and that opens `/dev/tty` to read it or to change its settings, as a
  password prompt does, stops there: until its run's deadline, or for good under a handle with none. Give that run the
  terminal as its standard input.
- While a child has the terminal, the program's own read of it, or a change of its settings, stops the program's job, or,
  where no shell could resume the job, fails (`Console.stdin()` then reads the end of input). Read before the child starts or
  after it has ended, or give the child another standard input (`none`, `bytes` or a pipe), which lends it nothing.
- A SIGSTOP sent to the child alone (`signal(Signal.stop)`) does not give the terminal back, so a read of the program's then
  stops its job. Resume the child (`signal(Signal.resume)`) before the read, or stop the whole job with Ctrl-Z.
- A program that ends while its child still has the terminal, as one killed with SIGKILL does, has it given back a moment after
  its own end, well under a millisecond. What follows the program in a script may read first and find the terminal taken: the
  shell stops the script, which `fg` continues, or the read fails. End such a program with a signal that it watches
  (`terminate`), and have it end its child and wait for it before it exits.
- A read of the terminal that a stop broke off (Ctrl-Z, or a read while the job is in the background) fails with `EINTR` once
  `fg` resumes the job, as under bash and zsh. A Maxon program reads again by itself; a child that takes the error for the end
  of its input has to read again.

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
| `MxSubprocess.run(executable Executable, arguments StringArray, deadline WaitDeadlineMs, workingDirectory WorkingDirectory = WorkingDirectory.inherit)` | `MxCollectedOutput` | Inherit the environment, no stdin, collect stdout and stderr up to 16 MiB each, and wait for the child for `deadline` milliseconds ([WaitDeadline](#waitdeadline)). |
| `MxSubprocess.runConfiguration(config Configuration)` | `MxCollectedOutput` | Run a configuration; `config.run()` calls this. |
| `MxSubprocess.runDetachedConfiguration(config Configuration)` | `ProcessHandle` | Start detached; `config.runDetached()` calls this. |

All of them throw `MxSubprocessError`. A run that fails on macOS after its child ran, where its end of the child's tree
did not finish, throws `treeNotEnded` with the cause `TreeEndCause.start` ([MxSubprocessError](#mxsubprocesserror)).

### WaitDeadline

```maxon
union WaitDeadline
	none
	within(timeoutMs WaitDeadlineMs)
end 'WaitDeadline'
```

How long a `StreamingSubprocess.wait` or a `waitExit` waits: `none` until the process ends, `within(timeoutMs)` at most
`timeoutMs` milliseconds, which is at least one (`WaitDeadlineMs` is `int(1 to u64.max)`, so a `Count` takes `as WaitDeadlineMs`
to be one). A run that collects a child's output takes the `WaitDeadlineMs` itself, never `none`. A deadline that passes on a run
or on `StreamingSubprocess.wait` kills the child's whole process tree and throws `timeout`, or `treeNotEnded` when that tree cannot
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

On POSIX a `name` is searched for on `PATH` alone, and an empty entry of `PATH` names no directory. The child is
the first file of the name that this process may execute, by its effective ids. Where it may execute none of them,
starting the first is refused as access denied (`spawnFailed`), and where no directory holds a file of the name the spawn
throws `executableNotFound`. On Windows the search follows `CreateProcessW`'s
order: the directory the running program was loaded from, this program's working directory while
`NoDefaultCurrentDirectoryInExePath` is unset, the system directory, the 16-bit system directory, the
Windows directory, then `PATH`. On Windows a name with an extension is tried as given, and a name without
one is tried with each `PATHEXT` extension in turn.

| Member | Returns | Description |
|--------|---------|-------------|
| `resolve()` | `FilePath` | The arm as a path, without searching `PATH`. Throws `ExecutableError.notFound` only for a name that is not a valid path; it is not an "is this installed" check. |
| `displayName()` | `String` | A readable form for messages. |

### ExecutableError

```maxon
enum ExecutableError implements Error
	notFound
end 'ExecutableError'
```

What `Executable.resolve()` throws for a name that is not a well-formed path. A missing executable is not this error: the
spawn reports it as `MxSubprocessError.executableNotFound`.

### Wsl

`Wsl` builds what a Windows program starts to run a Linux program in WSL's default distribution: `wsl.exe --exec /bin/sh -c
"exec <words>"`. The whole command line is one argument and each word in it is single-quoted for the shell, because `wsl.exe`
refuses an empty argument. `exec` leaves no shell in the process tree. The Linux program gets the variables that `WSLENV`
names, and starts in the Windows working directory as WSL translates it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Wsl.executable()` | `Executable` | `wsl.exe`, by name. |
| `Wsl.maxonRun(program, launcher:, arguments:, token:, ends:)` | `WslRun` | The run of the Maxon program built for x64 Linux at `program`, a Windows path with a drive, with `arguments`, under the launcher at `launcher`, a path of the same kind: its `arguments`, those of `wsl.exe`, and its `route`, the `LauncherRoute` that reaches the program's Linux tree (`WslRun`). The launcher is a program built for x64 Linux that calls `Wsl.serveLaunch()` (below): one that does nothing else serves any program, and a program that calls it can be given as both paths. The launcher starts first, starts the program and ends as it ends (`runtime/README.md`, `linux_reaper.maxon`). WSL's `Relay` can lose the last output of a process it reaps among the orphans it adopted; under the launcher, `Relay` has only the launcher as its child, and every orphan of the program's tree belongs to the launcher. The Linux processes are outside the tree of the Windows run of `wsl.exe`, so the launcher ends them, as `ends` says ([`WslLauncherEnds`](#wsllauncherends)): with `atExit`, once the program has ended, the launcher ends every process of the program's tree still running and writes a line of each at the end of the program's standard error, framed with `token`, which `Wsl.leftRunning` takes out; with `atExitOrDeadline` it also holds the run's deadline, counted from the program's start inside Linux, and the Windows run takes `transportDeadline`, a backstop past it. `token` names the launch, in the launcher's arguments, so that the route finds the launcher of one run: a `Configuration` takes the route as its `launcherRoute`, a `StreamingSubprocess` with `setLauncherRoute` and `runChildFedAfterLine` as `launcherRoute`, and the Windows run's deadline, its `RunEnd` and `endTree()` then run a second `wsl.exe` command with the verb `dump` or `end`: the program is sent SIGQUIT (its dump, within `dumpGrace`), or the whole tree below the launcher is ended and the command exits once it is, 0 when every process has ended, so that `endTree()` is `ended` or `survived` for the Linux tree. A launcher the command does not find has nothing below it to end, its program having exited, or has not started and is ended by WSL's hangup once it does: the end is complete, and no dump is asked. WSL's hangup to the launcher once `wsl.exe` has ended ends the tree only for a run that dies. A start that the distribution's shell or the launcher refuses is framed with `token` whatever `ends` says ([`WslStartFailure`](#wslstartfailure)), which `Wsl.leftRunning` reads. Throws `WslError.noDrive` where either path has no drive. |
| `Wsl.serveLaunch()` | — | Makes this program one that `maxonRun` can be given as its launcher. A process that `maxonRun`'s line or route started as a launcher serves there before `main` runs and ends there; in every process that reaches this call it returns at once. Only a program whose code reaches a call of it holds the launcher's code: any other, started as a launcher, exits 127 with a message that names the reserved argument. Only Linux has a launcher. |
| `Wsl.leftRunning(stderr, token:)` | `WslLeftRunning` | Extracts the launcher's reports from standard error. The [result](#wslleftrunning) holds the program's output, the processes left running and any signal, timeout or start failure. A frame runs from the last `@@maxon-spec@@!` on a line to a tab and the token at the end of that line. It may follow output on the same line. A frame with another token or no token stays in `stderr`. |
| `Wsl.distributionProgram(program, arguments:)` | `StringArray` | The arguments that run one of the distribution's own programs (`/bin/sh`, `cat`), found as its shell finds it, with `arguments`. Such a program runs under no launcher, so it is `Relay`'s child, and its last output can be lost when an orphan of its tree ends at the same time. |
| `Wsl.readiness()` | `WslReadiness` | Whether this host runs Linux programs through WSL: it starts `/bin/true` in the default distribution, waits up to 60 s for it to exit, ends the probe's process tree (`wsl.exe` leaves `wslhost.exe` running in it) and judges the exit code with `readinessOf`. `unstarted(error)` when `wsl.exe` does not start or does not exit within the wait. |
| `Wsl.readinessOf(exitCode)` | `WslReadiness` | What a probe's exit code says: `ready` for 0, and `noDistribution(exitCode)` for any other, as `wsl.exe` exits on a host with no distribution installed. |
| `WslReadiness.problem()` | `Option with String` | Why WSL runs no program, with the fix (`wsl --install`, or `wsl --install -d Ubuntu` and starting it once), or none for `ready`. |
| `Wsl.path(windowsPath)` | `String` | The path in WSL of a Windows path with a drive: `C:\dir\file` becomes `/mnt/c/dir/file`, with the drive letter in lower case and each `\` a `/`. Throws `WslError.noDrive` when the path does not start with a drive letter and a colon. |

A launcher of any program is this one, built with `maxon build --target=x64-linux`:

```maxon
function main() returns ExitCode
	Wsl.serveLaunch()
	return 127
end 'main'
```

A Windows program that runs `C:\out\app`, a program built for x64 Linux, under that launcher at `C:\out\launcher`:

```maxon
function main() returns ExitCode
	var args = StringArray.create(0)
	args.push("--version")
	let run = try Wsl.maxonRun("C:\\out\\app", launcher: "C:\\out\\launcher", arguments: args, token: "app-run", ends: WslLauncherEnds.atHangup) otherwise return 1
	var config = Configuration.create(Wsl.executable(), deadline: 60000)
	config.arguments = run.arguments.clone()
	config.launcherRoute = Option.some(run.route.clone())
	let result = try config.run() otherwise return 1
	return match result.status 'status'
		exited(code) gives try code as ExitCode otherwise 1
		signalled(signal) gives 1
	end 'status'
end 'main'
```

### WslError

```maxon
enum WslError implements Error
	noDrive
end 'WslError'
```

What `Wsl.path` and `Wsl.maxonRun` throw for a Windows path that names no drive, which WSL would find it on.

### WslRun

A Maxon program's run through WSL, which `Wsl.maxonRun` makes: the arguments of `wsl.exe` that start it, and the route that a run
takes with them. No launch line is built without the route that matches it.

| `WslRun` member | Type | Description |
|-----------------|------|-------------|
| `arguments` | `StringArray` | The arguments of `wsl.exe` that start the program. |
| `route` | [`LauncherRoute`](#launcherroute) | The route that reaches the program's Linux tree for the deadline of the Windows run, its `RunEnd` and `endTree()`. |
| `transportDeadline` | `WaitDeadline` | The deadline to give the Windows run of `wsl.exe`. `none` where the launcher holds no deadline. With `WslLauncherEnds.atExitOrDeadline`, a backstop that fires only for a transport that did not end: the program's deadline and dump grace, which the launcher counts from the program's start inside Linux, then 60 s for WSL's own start and end of its session, as `go test` kills a test binary a minute past the `-timeout` that the binary holds itself; `none` for one past the end of the clock. |
| `WslRun.create(arguments StringArray, route LauncherRoute, transportDeadline WaitDeadline)` | `WslRun` | Takes all three. |

### WslLauncherEnds

```maxon
union WslLauncherEnds
	atHangup
	atExit
	atExitOrDeadline(deadlineMs WaitDeadlineMs, dumpGrace WaitDeadline)
end 'WslLauncherEnds'
```

What WSL's launcher of a Maxon program ends besides its whole tree on WSL's hangup, which it gets once `wsl.exe` has ended
(`Wsl.maxonRun`). `atHangup` ends nothing else: what the program left running runs on until then. `atExit` ends every process
the program left running once it has ended, as a run with `Configuration.endsTreeAtExit` does (the trees of the program's own
attached runs end with it, and are not named), and names each in a frame with the token at the end of the program's standard
error (`Wsl.leftRunning`). If a signal ended the program, the launcher also reports its number in a frame with the token
before raising the signal itself. `atExitOrDeadline(deadlineMs, dumpGrace)` does that and
holds the run's deadline, `deadlineMs` counted from the program's start inside Linux, so WSL's own start and end of its session
count for nothing: at the deadline the program is sent SIGQUIT for the dump of its runtime's state where `dumpGrace` is `within`,
and given that long to write it and end, then its whole tree is ended and a frame of the deadline is written with the token, which
`Wsl.leftRunning` reads as `timedOut`. The Windows run then takes `WslRun.transportDeadline` as its deadline.

### WslLeftRunning

What `Wsl.leftRunning` found in the standard error of a program whose tree WSL's launcher ended.

| `WslLeftRunning` member | Type | Description |
|-------------------------|------|-------------|
| `stderr` | `String` | The program's standard error without the launcher's frames. |
| `left` | `DescendantProcessArray` | Each process the launcher ended once the program had ended. |
| `timedOut` | `bool` | Whether the launcher ended the program's tree at the deadline it holds (`WslLauncherEnds.atExitOrDeadline`). |
| `startFailure` | `Option with WslStartFailure` | Why the program did not start, where it did not: the frame of the refusal that carries the run's token, written by the shell or the launcher alone. A program that exits 126 or 127 itself has none. |
| `signal` | `Option with Count` | The Linux signal that ended the program, reported by `atExit` or `atExitOrDeadline`. An ordinary exit, a refused start and a timeout have no signal frame. |
| `WslLeftRunning.create(stderr String, left DescendantProcessArray, timedOut bool, startFailure Option with WslStartFailure, signal Option with Count = Option.none)` | `WslLeftRunning` | Constructs the report. The signal defaults to `none`. |

### WslStartFailure

```maxon
union WslStartFailure
	shellRefused(status ExitInt)
	launcherRefused(errno OsErrorCode)
end 'WslStartFailure'
```

Why a Maxon program that `Wsl.maxonRun` ran did not start. `shellRefused(status)`: the distribution's shell could not execute the
launcher and exited with `status`, 127 where the launcher's path names nothing and 126 for any other refusal; the shell's message is
in the standard error before the frame, and the errno is not known to it. It says nothing of the program, which was not tried.
`launcherRefused(errno)`: the launcher could not execute the program, with the `errno` of the refusal: the program's path names
nothing, or what it names cannot be executed. Each is a frame with the run's token written by the one that refused, so a program that
exits 126 or 127 itself is a program that ran.

### WslReadiness

```maxon
union WslReadiness
	ready
	unstarted(error MxSubprocessError)
	noDistribution(exitCode ExitInt)
end 'WslReadiness'
```

What `Wsl.readiness` found: whether WSL's default distribution runs a Linux program. `ready` is a probe that exited 0;
`unstarted(error)` is a probe that did not run to its end, because `wsl.exe` did not start (WSL is not installed) or ran past the
probe's deadline; `noDistribution(exitCode)` is a probe `wsl.exe` ran and that exited with another code, as on a host with no
distribution installed. `WslReadiness.problem()` ([Wsl](#wsl)) gives the fix.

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

Create one with `Configuration.create(executable, deadline: ms)` (or `Configuration.create(executable, deadline: ms, workingDirectory: WorkingDirectory.at(dir))`),
assign the fields you need, then run it. `ms` is the run's deadline, a `WaitDeadlineMs` that every run which collects the child's output requires.

| Field | Type | Default |
|-------|------|---------|
| `executable` | `Executable` | as given |
| `arguments` | `StringArray` | empty |
| `workingDirectory` | [`WorkingDirectory`](#workingdirectory) | `inherit` |
| `environment` | `Environment` | `inherit` |
| `standardInput` | `InputSource` | `none` |
| `standardOutput` | `OutputDestination` | `collect` up to 16 MiB |
| `standardError` | `OutputDestination` | `collect` up to 16 MiB |
| `deadline` | `WaitDeadlineMs` | as given |
| `dumpGrace` | [`WaitDeadline`](#waitdeadline) | `none` |
| `launcherRoute` | `Option with` `LauncherRoute` | `none` |
| `runEnd` | `Option with` [`RunEnd`](#runend)`.handle` | `none` |
| `endsTreeAtExit` | `bool` | `false` |
| `platformOptions` | `PlatformOptions` | `PlatformOptions.defaults()` |

| Method | Returns | Description |
|--------|---------|-------------|
| `Configuration.create(executable Executable, deadline WaitDeadlineMs, workingDirectory WorkingDirectory = WorkingDirectory.inherit)` | `Configuration` | A configuration with an empty argument list, the given working directory, the inherited environment, no stdin, both output streams collected up to 16 MiB and the given deadline. |
| `run()` | `MxCollectedOutput` | Run and collect. Throws `MxSubprocessError`. |
| `runDetached()` | `ProcessHandle` | Start without waiting and return the child's handle, opened before the program lets go of the child, so it names the child however soon the child ends; the program closes it (the child outlives it), and `identity()` of it is what another process opens the child by. Its standard streams are those the configuration names: an output to `collect` is discarded, since nothing of this program reads it, and an input of `bytes` or `hold` throws `spawnFailed`, since nothing writes it. The process leads a tree of its own: a session on Linux and macOS, and on Windows a job object named `Local\maxon-tree-<pid>`, which it holds open until it ends. No signal of the keys of this program's terminal reaches it ([The terminal](#the-terminal)). It and every process it starts are outside the tree of every child this program starts, and of any `killTree()`, and it outlives this program, as no process of an attached run's tree does: that tree ends with the program. It belongs to none of this program's runs, so no deadline or `endTree()` of theirs ends it. Where this program is itself of the tree of another program's run, the detach belongs to that tree on Windows and Linux and ends with that run's deadline or `endTree()` ([MxSubprocessError](#mxsubprocesserror)): on Windows through the run's job, and on Linux through the run's reaper even when the detach's parent has exited. On macOS a run's tree is the process groups the run holds, and the detach, which leads a session of its own, is outside it: that run's end leaves it running. Throws `MxSubprocessError`: `detachRefused` on Windows when the job this program runs in does not allow breakaway, `spawnFailed` on Linux when the child cannot start its own session, and `spawnFailed` for an input of `bytes` or `hold`. |

`endsTreeAtExit` ends the child's whole process tree the moment the run sees the child exit, before its output has ended, the
tree a deadline ends (a Linux run's reaper's descendants, the Windows job, the process groups the run holds on macOS:
[MxSubprocessError](#mxsubprocesserror)). The result's `exitTreeEnd` ([MxCollectedOutput](#mxcollectedoutput)) names each process of the tree that
still ran then, each ended, so a process the child left holding a pipe of the run ends with it, and the run returns at once,
naming it, rather than at its deadline. It is Go's `exec.Cmd.Wait` with `WaitDelay`, which closes the pipes a process outside
the child holds once the child has exited, with no grace: the run ends that process instead of waiting for it, and says which
it was. The tree of an attached run that the child made is no process the child left running: it ends with the child, by that
run's own end, which this end waits for on Linux and macOS, and none of it is named. A deadline or `RunEnd` that ended the tree first leaves it nothing to do (`notAsked`), and the run is still a
`timeout`. On macOS a process that leads a session of its own is outside the run's tree, so a detach of the child is left
running and not named. `false` leaves what the child started running, as Go does. `runChildFedAfterLine` takes
`endsTreeAtExit` too, and its report's `exitTreeEnd` answers it.

### PlatformOptions

Knobs that only one OS reads. On Windows a child shares this program's console, and Ctrl+C at it reaches the child
([The terminal](#the-terminal)).

| `PlatformOptions` member | Type | Description |
|--------------------------|------|-------------|
| `windowsHideWindow` | `bool` | Gives the child a console of its own, which has no window to show, even when this program has one; the child then shares neither this program's console nor Ctrl+C at it. A child of a program that has no console (a service, a GUI program, an agent's tool) and a detached child always get such a console, so no child, and no console program it starts, opens a window. |
| `windowsCreateNewProcessGroup` | `bool` | Makes the child lead a process group of its own on Windows. |
| `PlatformOptions.defaults()` | `PlatformOptions` | Both fields false. |

### LauncherRoute

How a run reaches the program of a child whose own process is only the transport to where the program runs (`wsl.exe` for a Linux
program under WSL): a command, `executable`, and its `arguments`. A run starts it with the verb `dump` or `end` as one more
argument when its deadline or `endTree()` asks the child for its dump (within `dumpGrace`) or ends its tree. The command does the
verb where the program runs and exits 0 once it is done, another code where it could not: no dump is then asked, no end is
complete, and the run's `endTree()` is `survived`. `Wsl.maxonRun` makes the route with the arguments of its launch.

A run with a route, and each run of the route's command, waits at its child's exit for the child's own process tree to end by
itself, up to 5 s, in place of `endsTreeAtExit`: the transport's tree holds the transport's own processes (`wsl.exe` starts
`wslhost.exe`, which ends once the distribution's session it served has), and a run that returned at the transport's exit would
leave them running. On Windows a process of the tree has ended once its own handle says so, as `ProcessHandle.hasEnded` reads it,
which comes after the process has left the job's count. What still runs at the bound is ended and named in the result's
`exitTreeEnd`, which is `ended` with no process for a tree that ended by itself.

| `LauncherRoute` member | Type | Description |
|------------------------|------|-------------|
| `executable` | `Executable` | The command that does the verb. |
| `arguments` | `StringArray` | Its arguments, before the verb. |
| `LauncherRoute.create(executable Executable, arguments StringArray)` | `LauncherRoute` | Takes both. |

### RunEnd

`RunEnd` is a service, the end of a run that its caller asks for, as Go's `context` is for `exec.CommandContext`.
`spawn RunEnd.create()` gives its owner, the cancel, which the scope that holds it ends (`handle.shutdown()` then `wait()`), and its
`handle`, which a `Configuration` holds in `runEnd`, a `StreamingSubprocess` takes with `setRunEnd`, and `runChildFedAfterLine`
takes as `runEnd`. `end()`, sent from any green thread, ends the child of every run that holds the handle as its deadline would:
the child is asked for its dump where it has a `dumpGrace`, its whole process tree is ended, the run's own ends of the child's pipes are closed once the run has read every byte they held at the end (so a process outside the tree that holds them, on macOS one the child started, which leads a group of its own, does not hold the run, and nothing the child wrote before the end is lost), and `run()` throws `timeout` or
`treeNotEnded` carrying what the child had written (a `StreamingSubprocess`'s `wait` throws them too, and a fed child run reports
`ChildEnd.deadline`). The error carries the time the run took: `run()`'s duration, and for a `wait` the time that wait took,
where a `wait` deadline's carries its bound. It replies once the trees of the runs that took the handle before it are ended. A run
never waits on the service: it tells the service it holds the handle by a message that does
not reply, so a service's message or factory may run a child that holds one. A run whose message arrives after the end was asked
for has its child ended by the service as the message arrives; one that takes the handle of a service that has ended ends its
child itself as it starts; an end asked for after a run has given its result does nothing to it, so it does not reach the child
that the cancel of a run's coroutine (`p.cancel()`) left running. A message of a task's cancelled coroutine is refused where the
service is behind, which ends no child: the run then ends by the cancel, and `setRunEnd` throws. Where the caller's own `endTree()`
ended the tree first, the `wait` gives the exit that end made. The owner's `shutdown()` is the end too, and so is `cancel()`, the
kind to post when another service's end is the run's end (`stop.notifyStopped(RunEnd.cancelOf(runEnd))`). A test holds a program at a point with it:
the program says it has reached the point, by a file it writes, and the test asks for the end then, where a deadline counted
from the spawn would race the program.

| Member | Returns | Description |
|--------|---------|-------------|
| `RunEnd.create()` | `RunEnd` | The state of an end that nothing has asked for, which `spawn` starts. |
| `end()` | `bool` | A message: ends the child of every run that holds the handle as its deadline would, and every later run's as it arrives, and replies once the trees of the runs that took the handle before it are ended: `true` where this call asked for the end, `false` where it was asked for already. |
| `endAsked()` | `bool` | A message: whether `end()` has been asked, which tells a run that the `RunEnd` ended from one that its deadline ended, since both throw the same error. |
| `cancel()` | — | A message that does not reply: ends the service as its owner's `shutdown()` does, which is the end. |
| `RunEnd.cancelOf(runEnd)` | `PostedMessage` | The message that posts `cancel()` to the `RunEnd` of `runEnd`, which only the library's module can make: `stop.notifyStopped(RunEnd.cancelOf(runEnd))`. |


### Environment

```maxon
union Environment
	inherit
	inheritUpdating(overrides EnvMap)
	custom(vars EnvMap)
end 'Environment'
```

What environment the child sees.

| Environment | The child sees |
|-------------|----------------|
| `inherit` | This process's environment |
| `inheritUpdating(overrides)` | This process's environment with `overrides` applied |
| `custom(vars)` | Exactly `vars` |

`EnvMap` is `Map with String, String`. On Windows variable names compare as `Process.envNameKey` folds
them, ignoring case: an override replaces the inherited variable of any spelling and the child sees the
override's spelling, and a map that names one variable in two spellings makes the spawn throw
`SubprocessError.spawnFailed`. The variables a map gives a child, all of `custom`'s and those `inheritUpdating` adds,
are written in name order.

### InputSource

```maxon
union InputSource
	none
	inherit
	bytes(data String)
	file(path FilePath)
	hold
end 'InputSource'
```

What the child's standard input is.

| InputSource | The child's stdin |
|-------------|-------------------|
| `none` | Closed; reads see end of input immediately |
| `inherit` | This process's stdin; where that is the terminal, the child reads it ([The terminal](#the-terminal)) |
| `bytes(data)` | `data` whole, NUL bytes included, then end of input. A child that exits or closes its stdin before reading all of it ends the feed, and the run reports the child's own exit status |
| `file(path)` | The file's contents |
| `hold` | A pipe that stays open and silent until the child exits, so a read blocks |

### OutputDestination

```maxon
union OutputDestination
	discard
	inherit
	collect(limitBytes ByteLimit)
	file(path FilePath)
end 'OutputDestination'
```

Where the child's standard output or standard error goes.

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

### MxCollectedOutput

What a run that collected its output gives. It has public fields and a factory.

| Field / method | Type | Description |
|----------------|------|-------------|
| `MxCollectedOutput.create(status TerminationStatus, stdout String, stderr String, pid Pid, durationMs DurationMs, usage ProcessUse, exitTreeEnd ExitTreeEnd)` | `MxCollectedOutput` | A result of the given parts. |
| `status` | `TerminationStatus` | How the child ended |
| `stdout`, `stderr` | `String` | Collected output (empty unless collected) |
| `pid` | `Pid` | The child's process id, for display: the run reaped the child by the time it returned, so the id may name another process and is never opened |
| `durationMs` | `DurationMs` | Wall time the run took |
| `usage` | `ProcessUse` | What the child used, as the reap that took it measured it: its processor time and its peak resident memory, each `unsupported` where the system gave none |
| `exitTreeEnd` | `ExitTreeEnd` | What the end of the tree at the child's exit did (`Configuration.endsTreeAtExit`, or the wait for the tree of a run with a `launcherRoute`: [LauncherRoute](#launcherroute)) |
| `succeeded()` | `bool` | Exited with code 0 |
| `exitCode()` | `ExitInt` | The raw code |

### TerminationStatus

```maxon
union TerminationStatus
	exited(code ExitInt)
	signalled(code ExitInt)
end 'TerminationStatus'
```

How the child ended. On Linux and macOS a child that a signal killed is `signalled(signal)`, carrying the signal number; every
other end is `exited(code)`. A Windows child that ended abnormally is `exited` with its NTSTATUS code.

| Method | Returns | Description |
|--------|---------|-------------|
| `isSuccess()` | `bool` | True for `exited(0)`. |
| `code()` | `ExitInt` | The number either way. |

### ExitTreeEnd

```maxon
union ExitTreeEnd
	notAsked
	ended(left DescendantProcessArray)
	notEnded(left DescendantProcessArray, reason DescendantsEndError)
end 'ExitTreeEnd'
```

`notAsked` is a run that did not ask for the end, or whose deadline or `RunEnd` ended its tree first; `ended` names every process
of the tree that still ran when the child exited, each ended; `notEnded` names those it ended and why it could not end every one,
as `Process.endDescendants()` throws: `unlisted` where the host could not list the tree, `unfinished` where its bound
passed before it was done with none it found still running, and `survived(pid)` where one still ran five seconds after its kill.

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
	outputHeld(streams HeldStreams, status TerminationStatus, stdout String, stderr String, exitTreeEnd ExitTreeEnd)
end 'MxSubprocessError'

enum HeldStreams
	stdout
	stderr
	both
end 'HeldStreams'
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

**The tree of every attached run ends when the program that started it ends, however it ends** (a hard kill
included), on every host, and no caller asks for it. A run that has finished or been released keeps its tree until
the program ends or the tree is empty. A process that must outlive the program that starts it is started with
[`runDetached()`](#mxsubprocess): only a `runDetached()` that the program itself makes outlives the program, and a
detach that a member of a run makes stays in the run's tree on Windows and Linux (on macOS it leaves the groups the run
holds, and is outside the tree).

- **Windows:** the child is created suspended inside a job of the program's own, which ends it if the program ends first, and
  runs only once it is inside the run's job object, so no instant passes in which it runs outside it. The
  job ends its members when its last handle closes, and only this program holds that handle, so the tree ends when the
  program ends however it dies. Nothing leaves the job, and a process that breaks away
  inside it (a fork of msys's `sh`) stays in it, so the tree is the job's members whether or not their parents still
  run. A run that finishes or is released while its tree still runs leaves its job to the program, which keeps it
  until the job has no active process. Windows 10 or later is needed; on an older system a start that runs a child
  stops the program with a message that says so.
- **Linux:** each run has a reaper, a process of the runtime that this program starts for the run and that starts the
  child, so the reaper is the child's parent: the child's `getppid`, its `/proc/<pid>/status` and `ps` name the
  reaper (`maxon-reaper`), not this program, and a run costs one process more. The child is in this program's process group,
  and the reaper leads a session of its own, so that no key of a terminal and no signal to that group ends or stops it before
  it has ended the tree. The reaper is a child subreaper, so
  every process the child starts is its descendant, and so is every one of theirs whose parent has exited. An end walks
  down from the reaper; each process it finds is opened by a pidfd and its start time, stopped, killed and waited for
  through that identity, so that a process which took a listed id is never signalled, and each is ended however it was
  started, a leader of a group or a session of its own included. The reaper of a run of this program is never an end's
  victim; the reaper of another program's run that an end reaches (a run made inside the tree, or one whose program has
  ended) is ended with the tree, and no end answers a reaper (`Process.endDescendants`, the frames of a test's exit
  gate), since whether one is still there when an end looks depends on when it saw its program end. The reaper
  watches this program through its pidfd: when this program ends, however it ends, the reaper ends the run's tree as an
  end does, then exits. It also exits once the run is released and nothing of its tree is left. A run's reaper is the program's own executable started
  again through `/proc/self/exe`, so a start throws `spawnFailed` where `/proc` is not mounted or that link cannot be
  executed, its reason naming `/proc/self/exe` and the error number, never `executableNotFound`; its first argument, the
  control byte 0x01 then `maxon-reaper`, is reserved: a program started with it that starts no child, or without both of the
  reaper's descriptors open, exits with 127 before `main`, with a message that names the reserved argument. On Linux and
  macOS every first argument that begins with the control byte 0x01 then `maxon-` is reserved: a program started with one
  that it does not serve exits with 127 in the same way, and one that begins with the control byte and anything else
  reaches `main`.
- **macOS:** each attached run has an anchor, which this program starts before the child: the anchor leads the run's
  process group, the child joins that group, so that the child never runs with no anchor to end its group, and a run's
  end reaches it. The tree is the live members of the process
  group the run holds, which its anchor holds for as long as it lives, so no signal reaches a process that took a freed
  id. When this program ends, however it ends, the anchor sees the end of its input, ends its group as a run's end
  does, and exits; it also exits on its own once the start has finished (where the child has the terminal, once the child has
  ended) and its group has no live member but itself. An anchor ignores every signal but those of its own faults, so that a
  child's `kill 0` leaves it to end the tree, and for a child that has the terminal it lends it and gives it back
  ([The terminal](#the-terminal)). An end
  that kills a member waits for the anchors of the member's own runs to exit, so that their trees have ended when the end
  returns. An anchor is the program's own
  executable started again, a process a run costs: its standard input is a pipe from the program and its output the
  null device, and it holds none of a run's pipes. It is ended with its group, and no end answers an anchor, this
  program's or another's (`Process.endDescendants`, the frames of a test's exit gate). Its first argument is reserved as
  the reaper's is on Linux (the control byte 0x01, then `maxon-anchor`), and a program started with it that starts no child,
  or that leads no group of its own or has no start pipe, exits with 127 and a message that names the reserved argument. An end
  opens each live member of the held group
  by its unique id, then stops, kills and waits for each by that identity, newest first, lists the group again and
  repeats until it lists no live member but its holders, within the bound of `Process.endDescendants()`, and reaps the child after the end. The
  look again is what reaches a child that a stopped member was forking: it is in neither a listing nor the group's kill
  while the kernel creates it, and its forking parent is listed until it is. The group is ended even when the child
  itself has already exited. **A process that leaves its group is outside the tree**,
  as macOS has no subreaper and no record of a tree that a process cannot leave by its own act: one that leads a group
  or a session of its own (`setsid`, `setpgid`, a `runDetached()` made inside the tree) is left running by every end,
  and no end reports it. The child of a run that a Maxon program of the tree makes is in the group of that run's anchor,
  which the tree's end does not hold: no end reports it, and that anchor ends it when its program ends, which an end that
  kills the program waits for.
  A stop that meets a process inside its exec is lost, and the process runs on in its new image until its kill, so the
  name an end reports for it (the frames of a test's exit gate) can be the image it was leaving.

When the tree cannot be fully ended (on Linux `/proc`
cannot be read or listed, or, where the run's reaper was ended from outside, a process of the tree never showed its stop,
which may have started one that its kill then sent out of the tree, on macOS the processes or a group cannot be listed,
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

`detachRefused` is what `runDetached()` throws on Windows when the job this program runs in does not allow
breakaway. It carries the `GetLastError` code, and its reason says to run the program outside that job or allow
breakaway on it.

`outputHeld(streams, status, stdout, stderr, exitTreeEnd)` is what `MxSubprocess.run` and a `Configuration`'s `run()` throw for a run
whose deadline came after its child had exited, while a process other than it still held the write end of its `stdout`, its
`stderr` or both (`streams`; an error merged onto the output is the output's): a process it started in the background, or one
outside its tree that it handed the pipe. On Windows a process that `cmd` starts (`start`) inherits every handle `cmd` holds, so it
holds both outputs of the run whatever its own redirections say; a child that starts it through the library with its streams named
(`runDetached()` with `inherit`, `none` or `discard`) hands it only those. After the child's exit the run reads each stream to its end, as Go's `exec.Cmd.Wait`
waits for its copying goroutines, so a process that lets the pipe go before the deadline (a job that redirects its output once it
runs) is no failure; at the deadline the run takes what each pipe holds, then ends its tree: each stream holds every byte read, the
holder's included; `status` is the child's own and `exitTreeEnd` is what the end of its tree at the exit ended. Its reason names
the streams, says they are held, and gives the fix: wait for the process that holds the pipe before the child exits, or redirect
the output of a process that is meant to outlive it. A deadline before the child's exit, and a `RunEnd`, throw `timeout` or
`treeNotEnded` instead, held pipe or not, and a deadline after the exit whose end of the tree leaves part of it running throws
`treeNotEnded`, with every byte read: a process that outlives the end may be what holds the pipe. A streaming child's read of a held stream throws `StreamError.outputHeld` with the same
wording, for that stream alone, once `StreamingSubprocess.endAtDeadline()` has ended its run after the exit.
`HeldStreams.heldReason()` gives the wording.

At the child's exit the run also closes its end of the child's input and drops what it had not written, with no error, so a
process that holds the input's read end and never reads it does not hold the run. A later `writeStdin` or `writeStdinLine` of a
streaming child throws `ioFailed` (`the child's stdin is closed`).

`ioFailed(reason)` is also what `MxSubprocess.run`, a `Configuration`'s `run()`, `runChildFedAfterLine`, `StreamingSubprocess.wait`
and, with no reason, the built-in `Subprocess.run` throw when their coroutine is cancelled (`p.cancel()`) while they wait. A cancel
ends waits, never a process: a child that runs and what it started run on, whatever `endsTreeAtExit` says, and the child is reaped
once it exits. A run closes its ends of the child's pipes and drops the output it had read; a `StreamingSubprocess.wait` leaves the
child's streams as they are, and the child may be waited for again. The wait ends at once, or, where an end of the child's tree is in
progress (at its exit, at the deadline or by a [RunEnd](#runend)), once that end is made; a deadline or a `RunEnd` that has ended the
tree is the run's end, which throws `timeout` or `treeNotEnded`, and which `runChildFedAfterLine` gives as its report's `ending`. A
run made by a coroutine that is cancelled already starts its child and ends its wait the same way, unless the child has exited by
then and its output has ended. A cancelled run leaves its child to neither its deadline nor its `RunEnd`: a child that must not
outlive the run is ended by the `RunEnd`'s `end()` before the cancel or in place of it, and after the cancel by
`Process.endDescendants()`.

`statusLost(stdout, stderr)` is what `MxSubprocess.run` and `StreamingSubprocess.wait` throw for a
child that has ended while another process took its exit status, so the status is unavailable, before any
deadline fired; once a deadline has fired the answer is `timeout` or `treeNotEnded` wherever the status went. It carries the
output `run` collected; `wait` throws empty fields. Whether the status is available
depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go.
On Linux it is also the answer of a run whose reaper was ended from outside before it relayed the child's status
(the reaper's report of the child's exit comes first, so the answer never depends on timing), and an end of that run's
tree then reaches only what descends from the child.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | Renders any case as one line, such as `timed out after 5000ms, and the kill was sent to the child's whole process tree`. |
| `timedOut()` | `bool` | True for `timeout`. |
| `deadlineFired()` | `bool` | True for `timeout` and for a `treeNotEnded` whose cause is a deadline, so a caller can test for either without a `match`. |

### TreeEndCause

```maxon
union TreeEndCause
	deadline(elapsedMs DurationMs)
	start
end 'TreeEndCause'
```

`TreeEndCause` is what ended the tree of a `treeNotEnded`: a deadline that passed after `elapsedMs`, or a start that
failed after its child ran. The end of a run's [`RunEnd`](#runend) is its deadline, whose `elapsedMs` is the time the wait took.
The error's `deadlineFired()` is true for a `treeNotEnded` whose cause is a deadline and false for a start's, and its `timedOut()`
is false for both.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | The opening of the error's reason: `timed out after <ms>ms`, or `the start failed after the child ran`. |
| `deadlineFired()` | `bool` | True for `deadline`. |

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
| `StreamingSubprocess.spawnTraceable(executable, arguments:, workingDirectory WorkingDirectory, environment Environment, traced bool, standardInput StreamingInput = StreamingInput.pipe, standardOutput StreamingOutput = StreamingOutput.pipe, standardError StreamingErrorOutput = StreamingErrorOutput.pipe, endsTreeAtExit bool = false, platformOptions PlatformOptions = PlatformOptions.defaults())` | `StreamingSubprocess` | `MxSubprocessError` | As `spawnWithEnvironment`, each standard stream a pipe unless the three stream parameters say otherwise (below). With `traced`, the child is created for a debugger, which this process becomes: on Windows it is the calling thread's debuggee, and on macOS its task is created suspended at its entry until a debugger takes it (`MachTask.attach`) and resumes it, and the child ends if this process ends before the resume, even when this process ignores SIGHUP; on Linux the calling thread traces the child (`ProcessTrace`, which answers that thread alone, so the caller pins to its machine first: `Scheduler.pinToMachine`) and the child stops at its `execve`, before its first instruction, a stop the tracer's next `wait` reports, and is killed if its tracer ends first; a start whose trace the kernel refuses throws `spawnFailed` naming `PTRACE_SEIZE`, and for a refusal of permission the host's refusal as `notAttachable()` words it. A `poll` or `wait` of that child on the thread that traces it takes the end of each of its threads as the tracer's `wait` would, so it sees the child exit though the tracer was not waiting; one on another thread takes nothing the tracer is owed, and sees the exit once the tracer has taken those ends. The three stream choices work on every host. `endsTreeAtExit` ends the child's whole process tree the moment a `wait`, a `poll` or `release` sees the child exit, as `Configuration.endsTreeAtExit` does, and `exitTreeEnd()` answers what it ended. `platformOptions` is [PlatformOptions](#platformoptions), as `Configuration` takes it: `windowsHideWindow` gives the child a console of its own, which the end of this program's console host cannot reach between the child's creation and its first instruction. |
| `processId()` | `Pid` | `MxSubprocessError` | The child's operating-system process id, for display and the host's tools: once the child has been reaped it may name another process, so it is not opened. Throws once the handle is released. |
| `openProcess()` | `ProcessHandle` | `ProcessError` | The child as a `ProcessHandle` of its own, the program's to close, which outlives `release()`: opened by the identity the child's own open kept as it started, so it names this child and no later process of its id; `identity()` of it is what another process opens the child by. Throws `notFound` once the child is released, and once a `wait` or a poll has taken the child's status, which lets go of it on every host (`wait`); one opened before then keeps the child's id its own. |
| `writeStdinLine(line String)` | — | `MxSubprocessError` | Write `line` and a newline, NUL bytes included. Throws `ioFailed` when the write fails, including a write to a child that has exited or closed its stdin. |
| `writeStdin(text String)` | — | `MxSubprocessError` | Write `text` exactly as given, NUL bytes included, for a framed protocol. Throws as `writeStdinLine`. |
| `takeStdout()` | `ChildOutputReader` | `MxSubprocessError` | Take the child's stdout out as a [`StreamReader`](#stream), once: a second take throws `ioFailed`, and so does a take once the handle is released and a take of a stdout that is not a pipe (`the child's stdout is inherited`). The reader shares no data with the child, so a coroutine or a service can read it beside the child's owner. |
| `takeStderr()` | `ChildOutputReader` | `MxSubprocessError` | As `takeStdout()`, for the child's stderr, which throws `ioFailed` as well when it is not a pipe (`the child's stderr goes onto its stdout`, or `the child's stderr is inherited`). Reading stderr beside stdout keeps a child that writes a lot of it from blocking on a full pipe. |
| `pollExit()` | `ExitPoll` | — | Whether the child has exited, without blocking or killing it: `running`, `exited(code)`, or `reapedElsewhere` when another process has taken its exit status, so this process cannot tell whether it still runs. A poll that sees the exit takes the status and reaps the child, as `wait` does. Whether a status is available depends on whether the child finished dying before the process holding it, such as a debugger's stub, let it go. A released handle answers `running`. On Linux and macOS a child a signal killed reports `exited(128 + signal)`. |
| `pollTermination()` | `TerminationPoll` | — | As `pollExit()`, answering how the child ended: `signalled(signal)` for a child a signal killed on Linux and macOS, `exited(code)` otherwise. |
| `streamHasEnded(stream StdioStream)` | `bool` | — | Whether a read of the child's `stdout` or `stderr` has found the end of that stream, answering at once. A read latches the end, so reading the stream through its reader moves this to `true`; a stream nothing reads stays `false`. A read that failed, a stream held at the run's deadline and a released handle answer `true`. |
| `outputHasEnded()` | `bool` | — | Whether reads have found the end of both `stdout` and `stderr`: `streamHasEnded` for each. |
| `closeStdin()` | — | — | Close the child's stdin so it sees end of input. Idempotent. |
| `wait(deadline WaitDeadline = WaitDeadline.none)` | exit code | `MxSubprocessError` | Park the calling green thread until the child exits, or until `deadline` passes ([WaitDeadline](#waitdeadline)): then it throws `timeout` and kills the child's whole process tree, or `treeNotEnded` when that tree cannot be fully ended. The wait that takes the child's status lets go of the child, as Go's `Process.Wait` does, on every host: once it returns `details()` and `openProcess()` throw `notFound`, `hasEnded()` is true, `waitExit` and another `wait` give its exit again, and the run holds no handle of the child and has left no status of it untaken. On Linux and macOS the child is reaped, so `Process.open` of its id finds no process. On Windows every handle the run held to it is closed, and the process goes when the last handle any process holds to it closes, so `Process.open` of its id may still open the ended child for a while, and never another process: an id is not reused while a handle to it is open, and an `openProcess()` taken before the wait keeps the id the child's. The end of its tree after the wait still reaches every process the tree holds. A child whose exit status went to another process throws `statusLost`, and a failed wait `ioFailed`, as does one whose coroutine is cancelled while it waits: the child runs on, and may be waited for again. Both deadline errors carry empty output fields — a streaming child's bytes belong to the caller reading the streams. |
| `exitTreeEnd()` | `ExitTreeEnd` | `MxSubprocessError` | What the end of the child's tree at its exit did (`spawnTraceable`'s `endsTreeAtExit`, or the wait for the tree of a child given a launcher route: [LauncherRoute](#launcherroute); [ExitTreeEnd](#exittreeend)), once a `wait` or a `poll` has seen the exit: `notAsked` before then, for a child that did not ask for it, and where a deadline, `endTree()` or `RunEnd` ended the tree first. |
| `endTree()` | `TreeEnd` | — | Ends the child's whole process tree at once, the kill a `wait` deadline sends but with no wait to expire, and returns once every process it killed has ended, waiting at most five seconds for them. The child may already have exited: what it left running is the tree: on Windows and Linux every process the child started and theirs at any depth, whatever became of their parents, and on macOS the process groups the run holds, as [MxSubprocessError](#mxsubprocesserror) states for each host. The answer is `ended` when the tree is gone, `survived(osError)` when the child is gone but part of its tree could not be ended or had not ended within those five seconds (its code as `treeNotEnded`'s, [MxSubprocessError](#mxsubprocesserror)), and `unconfirmed(reason)` when the kill was refused and no wait saw the child end within those five seconds, or the handle is released. |
| `endAtDeadline()` | `TreeEnd` | — | Ends the child's run as a deadline the caller keeps ends it: the whole tree, as `endTree()` ends it, and each output stream with what its pipe holds, so a read parked on it returns. Where the child had exited by then, a stream whose pipe a process other than the child still held is held: its read gives what the pipe held and then throws `StreamError.outputHeld`; otherwise every stream reads to its end. Answers what `endTree()` answers. A read parks until its pipe ends or its run does, which this, `endTree()`, a `RunEnd`, a `wait` deadline and `release()` make; the child's exit alone ends no read. |
| `setDumpGrace(grace WaitDeadline)` | — | — | Give the child the dump grace of `Configuration.dumpGrace`: from then on a `wait` deadline and `endTree()` first ask the child for the dump of its runtime's state and wait up to the grace for it to exit, so its dump reaches the standard error the caller reads. `none` asks for no dump. Nothing after `release()`. |
| `setLauncherRoute(route Option with LauncherRoute)` | — | `MxSubprocessError` | Give the child the launcher route of `Configuration.launcherRoute`: from then on a `wait` deadline and `endTree()` reach the child's program through it, the dump asked within the grace and the tree below the program's launcher ended before the child's own process. Throws what starting the route's command would. Nothing after `release()`. |
| `setRunEnd(runEnd Option with RunEnd.handle)` | — | `MxSubprocessError` | Make the child's run one that the [`RunEnd`](#runend) of `runEnd`, where there is one, ends: its `end()` ends the child's tree as a `wait` deadline would, whether or not a `wait` is parked, at once where it was asked for already, and a `wait` that gives the child's exit after it throws what that deadline throws. Nothing after `release()`. Throws `ioFailed` where a task's coroutine is cancelled and a `RunEnd` is behind on its messages: the child runs on, and the `RunEnd` of `runEnd` does not end it; the one the child had may hold it still. |
| `usage()` | `ProcessUse` | — | What the child used, as the reap that took it measured it: its processor time, its peak resident memory and, on Windows, the most memory it had committed. It is known once `wait`, `pollExit` or `pollTermination` has taken the child's status; every figure is `unsupported` before that, after `release()`, where the system gives none, and for a child whose status nothing takes. |
| `details()` | `ProcessDetails` | `ProcessError` | What the host says of the child now, as `ProcessHandle.details` does of any process. Throws `notFound` once the child is released, and once a `wait` or a poll has taken its status, which lets go of it (`wait`). |
| `hasEnded()` | `bool` | `ProcessError` | Whether the child has ended, as `ProcessHandle.hasEnded` answers for any process: true once it has, whether or not it has been waited for. It reaps nothing and kills nothing. Throws `notFound` once the child is released. |
| `waitExit(deadline WaitDeadline = WaitDeadline.none)` | `ProcessWait` | `ProcessError` | Parks the calling green thread until the child has ended or `deadline` has passed, as `ProcessHandle.waitExit` does of any process, with these differences: the exit code of an ended child is the child's own on every host as `wait` reports it (`unsupported` only where its status went to another process), the child is reaped, and a deadline kills nothing and is at least 1 ms. Throws `notFound` once the child is released. |
| `notifyExit(message PostedMessage)` | `ExitWatch` | `ProcessError` | Arms `message` to be posted to its service once the child has ended, as `ProcessHandle.notifyExit` does of any process, which it shares the cost and the watch of (one parked green thread of the runtime for each armed watch). The child is left for `wait` or `pollExit` to reap, and a watch armed after either has taken its status is posted at once. `release()` drops a watch that is armed while the child runs, its message never handled. Throws `notFound` once the child is released; the message is dropped then. |
| `kill()` | — | `ProcessError` | Ends the child alone, as `ProcessHandle.kill` ends any process; `endTree()` ends its whole tree. The child is left for `wait` or `pollExit` to reap. Throws `notFound` once the child is released, and for a child that has ended, waited for or not. |
| `signal(signal Signal)` | — | `ProcessError` | Sends a signal to the child, as `ProcessHandle.signal` sends one to any process: a signal that ends a POSIX child makes its `wait` give 128 plus the number and `pollTermination` name it (`TerminationStatus.signalled`). Throws `notFound` once the child is released. |
| `release()` | — | — | Free the OS handle. Idempotent. Forgetting it leaks the handle and a process slot. A reader taken from the child throws `StreamError.closed` afterwards. |
| `released` | field | — | Whether the handle has been released. |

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

With `git` on `PATH`, it prints `true 0 exited 0`. `TreeEnd.displayReason()` renders what `endTree()` answers as one line for a
diagnostic ([TreeEnd](/docs/stdlib/process-management/#treeend)).

What a streaming child's standard streams are is chosen by the last three parameters of `spawnTraceable`, each defaulting to `pipe`:

| Parameter | Type | Cases |
|-----------|------|-------|
| `standardInput` | `StreamingInput` | `pipe`: a pipe the caller writes with `writeStdin` and closes with `closeStdin`. `none`: the null device, whose first read sees end of input. `inherit`: this process's own standard input. A write to an input that is not a pipe throws `ioFailed`. |
| `standardOutput` | `StreamingOutput` | `pipe`: a pipe the caller reads. `inherit`: this process's own standard output. |
| `standardError` | `StreamingErrorOutput` | `pipe`: a pipe the caller reads. `ontoOutput`: a duplicate of the child's standard output, so the two arrive in the order written. `inherit`: this process's own standard error. |

A stream that is not a pipe reads as at its end, and `takeStdout` or `takeStderr` of it throws `ioFailed` naming where it goes.

A read through a reader parks until bytes or the end of the stream arrive. An owner that must stay
responsive hands each reader to a service of its own, one per stream, and `awaitAny`s over `async` calls
awaiting the services' reads beside a timer coroutine; a deadline then ends the child's process tree, which
ends its streams and the reads parked on them.

### ExitPoll

```maxon
union ExitPoll
	running
	reapedElsewhere
	exited(code ExitInt)
end 'ExitPoll'
```

What `StreamingSubprocess.pollExit()` found. A child a signal killed on Linux or macOS is `exited(128 + signal)`.

| Method | Returns | Description |
|--------|---------|-------------|
| `childIsKnownGone()` | `bool` | True for `exited` alone: a `reapedElsewhere` child may still be running. |

### TerminationPoll

```maxon
union TerminationPoll
	running
	reapedElsewhere
	ended(status TerminationStatus)
end 'TerminationPoll'
```

What `StreamingSubprocess.pollTermination()` found: the child is still running, or how it ended ([TerminationStatus](#terminationstatus)).

### StdioStream

```maxon
enum StdioStream
	stdout
	stderr
end 'StdioStream'
```

One of a streaming child's two output streams.

### StreamingInput

```maxon
enum StreamingInput
	pipe
	none
	inherit
end 'StreamingInput'
```

What a streaming child's standard input is: a pipe the caller writes, none (the null device, whose first read sees end of input),
or this process's own, which the child reads where it is the terminal ([The terminal](#the-terminal)).

### StreamingOutput

```maxon
enum StreamingOutput
	pipe
	inherit
end 'StreamingOutput'
```

What a streaming child's standard output is: a pipe the caller reads, or this process's own.

### StreamingErrorOutput

```maxon
enum StreamingErrorOutput
	pipe
	ontoOutput
	inherit
end 'StreamingErrorOutput'
```

What a streaming child's standard error is: a pipe the caller reads, a duplicate of its standard output (one handle, so the order
the two were written in is kept), or this process's own.

### ChildOutput

One of a streaming child's output pipes as a byte source, which `takeStdout()` and `takeStderr()` wrap in a `ChildOutputReader`.

| `ChildOutput` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Up to `most` bytes that the pipe holds, parking until some arrive, the stream ends or the run ends; an empty array is the end of the stream. The child's exit alone ends no read: a process other than the child that holds the pipe keeps it open, as Go's copying goroutines wait for it. Throws `failed` when the read failed or answered nothing with the stream still open, `outputHeld` once the run ended after the child's exit (`StreamingSubprocess.endAtDeadline`) while a process other than it held the pipe (the bytes the pipe held come first), and `closed` once the child is released. |

### ChildOutputReader

`StreamReader with ChildOutput`: the reader of a streaming child's output pipe, which `StreamingSubprocess.takeStdout()` and `takeStderr()` give ([Stream](#stream)).

### ChildPump

`ChildPump.of(child, lineCap: LineCap = StreamMessageCap)` reads a streaming child's piped streams a line at a time, and a stream that is not a pipe is not read: it makes no event, not even `closed`. A line longer than `lineCap` is handed out as `said` pieces of at most `lineCap` bytes, each cut at a UTF-8 character boundary (the bytes of a character the cut passes through start the next piece), and the stream is read on, so a child that writes one never blocks on a full pipe. A sink therefore hears such a line through `heard`; no `broke` event reports it.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ChildPump.of(child StreamingSubprocess, lineCap LineCap = StreamMessageCap)` | `ChildPump` | `MxSubprocessError` | Takes the child's piped streams and starts a read of each. Throws what `takeStdout()` and `takeStderr()` throw. |
| `poll()` | `PumpEvent` | — | The event that has already arrived, without waiting: `silent` when none has, `exhausted` once the end of every stream has been given. |
| `next(waitMs DurationMs = DefaultPumpWaitMs)` | `PumpEvent` | — | As `poll()`, then waits up to `waitMs` for an event when none had arrived (0 waits for none), and answers `silent` when none comes. |
| `nextWithin(waitMs DurationMs, started InstantMs, deadlineMs DurationMs)` | `PumpEvent` | — | As `next(waitMs)`, with the wait cut to the time left of `deadlineMs` counted from `started`. |
| `stop()` | — | — | Consumes the pump and cancels every read that is parked on the child's streams, whether or not they have ended. |
| `release(child StreamingSubprocess)` | — | — | Consumes the pump, as `stop()`, and releases the child. |
| `drainAndRelease(child StreamingSubprocess, into Sink)` | — | — | Delivers every event to `into` until every stream has ended, with no bound but the child's exit, then releases the pump and the child. |

### PumpEvent

```maxon
union PumpEvent
	said(stream StdioStream, text String)
	closed(stream StdioStream)
	broke(stream StdioStream, reason String)
	held(stream StdioStream)
	silent
	exhausted
end 'PumpEvent'
```

What a `ChildPump` found: a line, or a piece of one past the cap, of `stream` (`said`); the end of `stream` (`closed`); a read of
`stream` that failed, with the reason (`broke`); a `stream` that a process other than the child held when the run ended after the child's exit (`held`); nothing yet (`silent`); or the end of every stream (`exhausted`).

| Method | Returns | Description |
|--------|---------|-------------|
| `deliverTo(sink Sink)` | — | Hands `said` to the sink's `heard`, `broke` to its `broken` and `held` to its `held`; every other event is not delivered. `Sink` is any type that implements [`ChildLineSink`](#childlinesink). |

### ChildLineSink

What hears a pump's lines.

| Requirement | Description |
|-------------|-------------|
| `heard(stream StdioStream, text String)` | A line, or a piece of one, that `stream` gave. |
| `broken(stream StdioStream, reason String)` | A read of `stream` that failed. |
| `held(stream StdioStream)` | A read of `stream` that found it held by a process other than the child when the run ended after the child's exit (`endAtDeadline`). |

### CappedRetention

The text of a line stream kept within a byte cap: `keep(line)` retains a line and its newline while they fit, and counts every line
from the first one that does not fit, which it drops.

| Member | Returns | Description |
|--------|---------|-------------|
| `CappedRetention.create(capBytes Count)` | `CappedRetention` | An empty retention that holds at most `capBytes` bytes. |
| `keep(line String)` | — | Retains `line` and a newline, or counts it as omitted once a line has not fit. |
| `take()` | `String` | The retained text, followed by a line `(<n> further lines omitted)` when any were dropped, and the retention is empty again. |

### WaitRefusal

```maxon
union WaitRefusal
	treeNotEnded(osError OsErrorCode)
	ioFailed(reason String)
end 'WaitRefusal'
```

Why a wait on the child failed: its process tree could not be fully ended (`os error <n>`), or the wait's I/O failed.

| Method | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | The refusal as one line. |

### ChildEnd

```maxon
union ChildEnd
	exited(code ExitInt)
	reapedElsewhere
	deadline(tree TreeEnd)
	waitFailed(refusal WaitRefusal)
end 'ChildEnd'
```

How a fed run's child ended: with its exit code, with its status taken by another process, at the run's deadline (also where a
`RunEnd` ended the run), with `tree` the answer of the end of the child's tree that ended it, or with a wait that failed.

### ChildRunReport

What `runChildFedAfterLine` gives of a run.

| `ChildRunReport` member | Type | Description |
|-------------------------|------|-------------|
| `ending` | `ChildEnd` | How the child ended. |
| `stdout`, `stderr` | `String` | The lines each stream gave, each ended by a newline. |
| `elapsedMs` | `DurationMs` | How long the run took. |
| `exitTreeEnd` | `ExitTreeEnd` | What the end of the tree at the child's exit did ([MxCollectedOutput](#mxcollectedoutput)). |
| `ChildRunReport.create(ending ChildEnd, stdout String, stderr String, elapsedMs DurationMs, exitTreeEnd ExitTreeEnd = ExitTreeEnd.notAsked)` | `ChildRunReport` | A report of the given parts. |

### FedChildOutcome

```maxon
union FedChildOutcome
	ran(report ChildRunReport)
	outputBroken(stream StdioStream, reason String, report ChildRunReport)
	outputHeld(streams HeldStreams, report ChildRunReport)
end 'FedChildOutcome'
```

What `runChildFedAfterLine` gives: the report of a run whose output was read to its end (`ran`), of one in which a read of
`stream` failed (`outputBroken`), or of one whose deadline came after its child had exited, while a process other than it still held `streams` (`outputHeld`;
the report holds every byte read, the holder's included). A run that ended at a deadline before the child's exit, at one after it
whose end of the tree left part of it running, at a `RunEnd` or on a wait that failed is `ran` whether or not a process holds the
output.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `runChildFedAfterLine(exe Executable, argv StringArray, workingDirectory WorkingDirectory, environment Environment, deadlineMs WaitDeadlineMs, anchor String, feed String, dumpGrace WaitDeadline = WaitDeadline.none, runEnd Option with RunEnd.handle = Option.none, endsTreeAtExit bool = false, launcherRoute Option with LauncherRoute = Option.none)` | `FedChildOutcome` | `MxSubprocessError` | Runs a child, reads its lines, writes `feed` and a newline to its stdin once a line of its stdout is `anchor`, and ends the run at the child's exit, at `deadlineMs`, or where a `RunEnd` ends it (where `runEnd` holds one). All the child wrote is read once it has exited; a process other than the child that still holds a pipe of its output then fails the run as `FedChildOutcome.outputHeld`, and a deadline, a failed wait or an exit taken elsewhere ends the run without it. `dumpGrace`, `launcherRoute` and `endsTreeAtExit` are those of `Configuration`. Throws what `setRunEnd` throws, and `ioFailed` where its coroutine is cancelled while it waits; the child then runs on. |

### HeldStreams

```maxon
enum HeldStreams
	stdout
	stderr
	both
end 'HeldStreams'
```

The output streams of a child that a process other than it held at its exit (`MxSubprocessError.outputHeld`).

| Method | Returns | Description |
|--------|---------|-------------|
| `heldReason()` | `String` | The wording of a held stream: it names the streams, says they are held, and gives the fix. `MxSubprocessError.outputHeld` and a streaming read's `StreamError.outputHeld` share it. |
| `with(stream StdioStream)` | `HeldStreams` | The streams held once the held ones of `self` are joined by `stream`. |
| `HeldStreams.ofStream(which StdioStream)` | `HeldStreams` | The streams that a streaming child's read of `which` found held. |

## SharedMemory

A `SharedSegment` is a noncopyable, named block of memory that several processes map at once: one publishes it under a
name, another adopts the same name and sees the same bytes. Available on `x64-windows` (Win32 section
objects), `arm64-macos` (`shm_open` and `mmap`) and both Linux targets (a `/dev/shm` file and `mmap`);
refused at compile time elsewhere.

### SharedSegment

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SharedSegment.create(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a section of `bytes` bytes under `name` and map it, adopting one already published under that name. |
| `SharedSegment.publish(name String, bytes SegmentByteCount)` | `SharedSegment` | `SharedMemoryError` | Publish a NEW section of `bytes` bytes under `name` and map it; a name already published is refused with `createFailed`. |
| `SharedSegment.withdraw(name String)` | — | `SharedMemoryError` | Remove `name`, so that a `publish` of it is a fresh section: for a name that a publisher that ended without its drop left behind, which a POSIX system keeps (`publish` of it is `createFailed`). Nothing on Windows, where a section goes with its last handle. Call it only for a name no live process publishes; an invalid name is `invalidName`, as for `publish`. |
| `segmentName()` | `borrowed String` | — | The name another process maps it by. |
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

### SharedMemoryError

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

### Lifetime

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

## Pid Space

A process id names a process only in the pid space that gave it, and processes of several spaces can share a directory (Windows
and WSL in one checkout, containers on one mount). These functions make every name a process leaves where another process may
meet it, `<prefix><space>-<pid>` with an optional `-<tail>`: `<space>` is twelve hexadecimal digits of the SHA-256 of the
host's system and `Process.namespace()`, and `<pid>` the id in ten digits, zero-filled. A process removes such a name only where
its space is the process's own and no process runs under its id; a process whose `Process.namespace()` is empty removes none.
They also replace a file whole: a reader, or a program that runs the file, meets the old file or the new one, never half of
either.

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `ownEntryAfterSweep(parent FilePath, prefix String, mutates problems StringArray, tail Option with String = Option.none, removal EndedRemoval = ...)` | `FilePath` | — | The path of this process's entry of `prefix` in `parent`, `-<tail>` added where `tail` holds one. It first removes, with `removal` (by default `Directory.removeTree`), every entry of `prefix` there, with or without a tail, whose process of this pid space has ended, and adds a sentence to `problems` for each it could not remove and where `parent` cannot be listed. It makes nothing and never waits on a process. |
| `ownEntryName(prefix String, tail String)` | `String` | — | The name of this process's entry of `prefix` ended by `-` and `tail`, `<prefix><space>-<pid>-<tail>`, for an entry that stays after its process ends and that no sweep of `prefix` removes, as a cache's segment. |
| `ownerHasEnded(name String, prefix String)` | `bool` | — | Whether the process of this pid space that made `name`, an entry of `prefix` with or without a tail, has ended: false for an entry of another space, or one named otherwise, whose end this process cannot judge. |
| `ownerState(name String, prefix String)` | `OwnerState` | — | What this process knows of the process that made `name`, an entry of `prefix` with or without a tail: `unjudged` for an entry of another space, or one named otherwise, which `ownerHasEnded` does not tell apart from one whose process runs. |
| `segmentName(serial SegmentSerial)` | `String` | — | The name of this process's shared-memory segment of `serial`, `md<space>-<pid>-<serial>`, at most 31 bytes, for `SharedSegment.publish`. |
| `besideOf(target FilePath, sweep BesideSweep)` | `Beside` | — | This process's files beside `target`, `<target>.tmp-<space>-<pid>-<role>-<nanoseconds>`. With `BesideSweep.byWriter` it first lists the target's directory once and removes the files beside `target` that ended processes of this space left. |
| `endedBesideFiles(paths StringArray)` | `StringArray` | — | The paths among `paths`, in their order, of files beside a target whose process, of this pid space, has ended: what the owner of a directory whose writers say `BesideSweep.byDirectoryOwner` removes. |
| `namesBesideFile(path String)` | `bool` | — | Whether `path` names a file beside a target, made by `besideOf` in a process of any pid space. |
| `replaceWhole(path FilePath, bytes ByteArray, mode FilePermission, sweep BesideSweep)` | — | `ReplaceError` | Write `bytes` to a new file beside `path` and rename it over `path`. If the system refuses the rename, as Windows can for a running executable, the old file may move aside first. Readers can find `path` absent during that move. If restoring the old file fails, `stranded` names it. Use `File.replace` for atomic visibility. |
| `copyWhole(from FilePath, to FilePath, mode FilePermission, sweep BesideSweep)` | — | `CopyError` | Read `from` and replace `to` with its bytes as `replaceWhole` does. |
| `writeNewFile(path FilePath, bytes ByteArray, mode FilePermission)` | — | `ReplaceError` | Create `path` exclusively and write `bytes`. An existing path stays intact. A failed write removes the new file or reports `unwritten(FileWriteError.partialFileLeft)` if cleanup fails. |
| `renameInto(from FilePath, to FilePath, aside FilePath, keepsEarlier bool, pausing BusyPauser = sleepsFor)` | `Displaced` | `ReplaceError` | Rename the new file at `from` to `to`. With `keepsEarlier` a file at `to` is first renamed to `aside`, so the caller can put it back; otherwise the new file is renamed over it, and only where the system refuses that is the file at `to` moved to `aside` first. A refused rename after a move aside attempts to restore the file and reports `stranded` if that fails. A directory at `to` is never moved. A rename that the system refuses as `busy`, a file that another program holds for a moment, is asked again as `renameWhileBusy` asks, each pause passed by `pausing`: only that one call, so a file moved aside is never moved twice and the step that was refused is the one reported. Any other refusal, a running executable at `to` included, is reported at once. |

| Type | Definition |
|------|------------|
| `EndedRemoval` | `function(FilePath) returns FilePathArray` — removes an entry an ended process left and gives what stayed |
| `SegmentSerial` | `int(0 to 99999)` — keeps every `segmentName` within 31 bytes |

Replacing a file whole, so that a crash never leaves it half written:

```maxon
function main() returns ExitCode
	let target = FilePath.init("docs-demo-notes.txt")
	try replaceWhole(target, bytes: "first\n".toByteArray(), mode: FilePermission.normal, sweep: BesideSweep.byWriter) otherwise return 1
	try replaceWhole(target, bytes: "second\n".toByteArray(), mode: FilePermission.normal, sweep: BesideSweep.byWriter) otherwise return 1
	let text = try File.readText(target.clone()) otherwise return 2
	try File.delete(target) otherwise return 3
	print(text)
	return 0
end 'main'
```

Output: `second`.

### Beside

The names of this process's files beside one target, which `besideOf` alone makes.

| Member | Returns | Description |
|--------|---------|-------------|
| `path(role BesideRole)` | `FilePath` | This process's file of `role` beside the target. |

### OwnerState

```maxon
enum OwnerState
	ended
	running
	unjudged
end 'OwnerState'
```

What `ownerState` knows of the owner of a name. `ended`: no process runs under its id. `running`: one does, or the host does not
say. `unjudged`: the name is of another pid space or no function here made it, or this process's own space has no name.

### BesideRole

```maxon
enum BesideRole
	written
	aside
end 'BesideRole'
```

`written`: the new bytes of a whole write, which a rename puts at the target. `aside`: the file that was at the target, moved
aside for that rename.

### BesideSweep

```maxon
enum BesideSweep
	byDirectoryOwner
	byWriter
end 'BesideSweep'
```

Who removes the files beside a target that ended processes left. `byDirectoryOwner`: the owner of the target's directory, with
`endedBesideFiles`, so a write there lists nothing. `byWriter`: the write itself, where no owner sweeps, as in a user's
directory.

### ReplaceError

```maxon
union ReplaceError implements Error
	unwritten(refusal FileWriteError)
	unrenamed(refusal FileRenameError)
	directoryThere
	unmovedAside(refusal FileRenameError)
	stranded(refusal FileRenameError, aside FilePath)
end 'ReplaceError'
```

`unwritten`: the write of the new file was refused. `unrenamed`: its rename into place was refused. `directoryThere`: a
directory is at the path, which the system reports as a denied access. `unmovedAside`: the move aside of the file there was
refused. `stranded`: the rename into place was refused after the file there was moved to `aside`, and it could not be moved back.

### CopyError

```maxon
union CopyError implements Error
	unread(refusal FileAccessError)
	unreplaced(refusal ReplaceError)
end 'CopyError'
```

`unread`: the file to copy could not be read. `unreplaced`: the copy did not replace its target.

### Displaced

```maxon
union Displaced
	nothingThere
	renamedOver
	movedAside(path FilePath)
end 'Displaced'
```

What `renameInto` did with what was at its target: found no file there to keep, renamed the new file over it, or moved it to
`path`.

## Debuggee

The debugger surface: `DebugPort` drives a debuggee through the Win32 debug API on Windows,
`ProcessTrace` drives one through `ptrace` on Linux, and `MachTask` drives one through its Mach task on macOS.
The types compile on every native target; an operation that reaches the debug channel of another host panics.
`DebugPort` and `ProcessTrace` each own a scratch region they reserve at `create()` (`isReady()` reports whether
they did) and release at `close()`; an operation after `close()` panics. `MachTask` reserves its region at `attach`.
A thread that a `DebugPort` or a `MachTask` suspends, and a task that a `MachTask` suspends, is held by it until its
resume, its `close()` or its drop, which lets every hold go, so none is left suspended by an owner that is gone.

A transfer through `ProcessTrace`'s `readMemory` or `writeCode` moves at most 512 bytes. A longer one
throws `unreadable` or `unwritable` before the debuggee is touched. `DebugPort` and `MachTask` move a transfer of any
length, a window of their scratch region at a time. A transfer of 0 bytes returns at once.

```maxon
enum DebuggeeError implements Error
	unreadable
	unwritable
	outOfBounds
end 'DebuggeeError'
```

`unreadable`: memory or registers the OS refused to read, or a read past `ProcessTrace`'s window.
`unwritable`: a write the debuggee refused, a write past `ProcessTrace`'s window, or a register block of the wrong size.
`outOfBounds`: a `RegisterBlock` offset off a word boundary or past the end.

A host that will not let this process trace another is refused in one text, which the sampler (`SamplerError.notAttachable`),
the debugger, `maxon profile` and a Linux traced start that the kernel refuses (`StreamingSubprocess.spawnTraceable`) all give:

| Function | Returns | Description |
|----------|---------|-------------|
| `notAttachable()` | `String` | The host's refusal to let this process trace another: what the host asks and how to give it. On macOS the task is given only for an image signed with `com.apple.security.get-task-allow`, to a user the developer tools let debug: run the program through `maxon execute` or `maxon test`, or sign a copy of it with the entitlement, and enable the developer tools (`sudo DevToolsSecurity -enable`). On Linux a process traces only one of its own user that no other tracer holds, unless it has `CAP_SYS_PTRACE`, and where Yama's `ptrace_scope` (`/proc/sys/kernel/yama/ptrace_scope`) is above 0, as it is read at the call, the text names its value and what each value refuses. On Windows a handle is given only to a process of the same user at the same or a higher integrity level, and none for a protected process. |

The built-in `Debuggee` record starts the debuggee the Windows `DebugPort` drives.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Debuggee.launch(executable Executable, arguments StringArray, outputToError bool)` | `Count` | `SubprocessError` | Start `executable arguments...` as this thread's debuggee (`DEBUG_ONLY_THIS_PROCESS`), on Windows only, and give its process id; its output and error are this process's own, or both this process's error where `outputToError` is true. Only the thread that launched it may wait for its events, so the caller pins itself to its machine first. |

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
| `DebugPort.create()` | `DebugPort` | — | A port with its scratch region and its table of held threads reserved. |
| `isReady()` | `bool` | — | True while the scratch region and the table are held. |
| `close()` | — | — | Resume every thread the port holds, and release the scratch region and the table. The drop does the same. |
| `waitEvent(budgetMs DebuggeeWaitMs)` | `DebugPortEvent` | — | Wait up to `budgetMs` for the next debug event. |
| `eventThread()` | `DebuggeeThreadId` | — | The thread that reported the last event. |
| `continueEvent(disposition DebugDisposition)` | `bool` | — | Let the debuggee run on from the last event, `handled` or `unhandled`; true when the OS accepted it. |
| `readMemory(process DebugHandle, address DebuggeeAddress, count DebuggeeByteCount)` | `ByteArray` | `DebuggeeError.unreadable` | `count` bytes of the debuggee's memory; a short read throws. |
| `writeCode(process DebugHandle, address DebuggeeAddress, content ByteArray)` | — | `DebuggeeError.unwritable` | Write `content` into code: lift the page protection, write, restore it and flush the instruction cache. |
| `readContext(thread DebugHandle)` | `RegisterBlock` | `DebuggeeError.unreadable` | The thread's `CONTEXT`: control, integer and floating-point registers. |
| `writeContext(thread DebugHandle, context RegisterBlock)` | — | `DebuggeeError.unwritable` | Set the thread's `CONTEXT` from a block of `CONTEXT` size. |
| `suspend(thread DebugHandle)` | `bool` | — | Suspend the thread and hold it until `resume`, `resumeAll`, `close()` or the drop; a thread held already stays held as it is. The port holds the thread and not the handle's value, which the system may give to another thread once it closes the handle: a closed handle names no thread, and a suspend through it is refused. False where the system refuses. |
| `resume(thread DebugHandle)` | `bool` | — | Resume a thread the port holds; false where it holds none. |
| `resumeAll()` | — | — | Resume every thread the port holds, through its own reference to each, so a thread whose handle the system has closed (by `detach`) is resumed too; the port stays ready. |
| `breakIn(process DebugHandle)` | `bool` | — | Make the debuggee raise a breakpoint. |
| `detach(processId DebuggeeProcessId)` | `bool` | — | Stop debugging the process and let it run. |
| `terminate(process DebugHandle, exitCode Win32ExitCode)` | `bool` | — | End the debuggee with `exitCode`, which `processExited` reports once the port answers the events before it; false where the system refuses. |

`DebugDisposition` is `handled` or `unhandled`.

### DebugHandle

An OS handle that a `DebugPortEvent` carries and that `DebugPort`'s operations take. A program passes it back and reads nothing
of it, and never closes it: the system closes a thread's handle once the port answers its `threadExited`, and the process's and
its threads' once the port answers `processExited` or `detach` stops debugging it. A handle the system has closed is refused
by the operations that take it, and a thread the port holds is still let go by `resume`, `close()` and the drop.

### DebugPortEvent

```maxon
union DebugPortEvent
	timedOut
	processCreated(processId DebuggeeProcessId, thread DebuggeeThreadId, process DebugHandle, threadHandle DebugHandle, imageBase DebuggeeAddress, threadBase DebuggeeAddress)
	threadCreated(thread DebuggeeThreadId, threadHandle DebugHandle, startAddress DebuggeeAddress, threadBase DebuggeeAddress)
	threadExited(thread DebuggeeThreadId)
	processExited(thread DebuggeeThreadId, exitCode DebuggeeExitCode)
	libraryLoaded(thread DebuggeeThreadId)
	exception(thread DebuggeeThreadId, code DebuggeeFaultCode, address DebuggeeAddress)
	other(thread DebuggeeThreadId)
end 'DebugPortEvent'
```

| `DebugPortEvent` case | Meaning |
|-----------------------|---------|
| `timedOut` | The budget passed with the debuggee silent. |
| `processCreated` | The debuggee started; `process` and `threadHandle` are its `DebugHandle`s, and `threadBase` is the address of its first thread's environment block (its TEB). |
| `threadCreated` | A thread started; `threadBase` is the address of its environment block. |
| `threadExited` | A thread ended. |
| `processExited` | The debuggee ended with `exitCode`. |
| `libraryLoaded` | A DLL loaded. |
| `exception` | An exception, with its fault code and address. |
| `other` | Any other debug event. |

### ProcessTrace

`ProcessTrace` addresses the debuggee by process and thread id.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ProcessTrace.create()` | `ProcessTrace` | — | A tracer with its scratch region reserved. |
| `ProcessTrace.unopened()` | `ProcessTrace` | — | A tracer with no scratch region, for a holder that traces on Linux alone: `isReady()` is false and `close()` releases nothing. |
| `isReady()` | `bool` | — | True while the scratch region is held. |
| `close()` | — | — | Release the scratch region. |
| `configure(process DebuggeeProcessId)` | `bool` | — | Trace new threads of `process` too, and kill it when the tracer exits. |
| `wait(budgetMs DebuggeeWaitMs, target TraceWaitTarget)` | `TraceReport` | — | Wait up to `budgetMs` for the target to report: `TraceWaitTarget.process(id)`, any thread of process `id`, or `TraceWaitTarget.thread(id)`, that thread alone. |
| `resume(thread DebuggeeThreadId, signal DebuggeeSignal, stepping bool)` | `bool` | — | Continue the thread, or single-step it when `stepping`, delivering `signal`; 0 resumes it silently. |
| `detach(thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Stop tracing the thread, delivering `signal`. |
| `cloneChild(parent DebuggeeThreadId)` | `DebuggeeThreadId` | `DebuggeeError.unreadable` | The id of the thread `parent` started, read while `parent` is stopped at the `cloneEvent` that reported it. The kernel has traced that thread since its birth, before its own first stop is reported. |
| `threadState(process DebuggeeProcessId, thread DebuggeeThreadId)` | `TraceThreadState` | — | What `/proc` says of one thread of `process`. |
| `signalThread(process DebuggeeProcessId, thread DebuggeeThreadId, signal DebuggeeSignal)` | `bool` | — | Send `signal` to one thread. |
| `signalWasSentByKill(thread DebuggeeThreadId)` | `bool` | — | True when the signal that stopped the thread came from `kill`. |
| `stopSignal(thread DebuggeeThreadId)` | [`TraceSignal`](#tracesignal) | `DebuggeeError.unreadable` | The signal of the stop the thread stands at, with its `si_code` and `si_addr`; at an event's stop, `SIGTRAP` with the event above the low byte of its code. |
| `threadPointer(thread DebuggeeThreadId)` | `RegisterWord` | `DebuggeeError.unreadable` | The stopped thread's thread pointer: `fs_base` on x64, `tpidr_el0` on arm64. |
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

### TraceReport

```maxon
union TraceReport
	nothing
	exited(thread DebuggeeThreadId, code DebuggeeExitCode)
	killed(thread DebuggeeThreadId, status DebuggeeExitCode)
	stopped(thread DebuggeeThreadId, signal DebuggeeSignal, event TraceEvent)
end 'TraceReport'
```

What `ProcessTrace.wait` found.

| `TraceReport` case | Meaning |
|--------------------|---------|
| `nothing` | The budget passed with the debuggee silent. |
| `exited(thread, code)` | The thread exited with `code`. |
| `killed(thread, status)` | A signal ended the thread; `status` is the raw wait status. |
| `stopped(thread, signal, event)` | The thread stopped with `signal`; `event` is a [`TraceEvent`](#traceevent). |

| Method | Returns | Description |
|--------|---------|-------------|
| `arrived()` | `bool` | True for every case but `nothing`. |

### TraceSignal

The signal a stopped thread stands at, as the kernel gives it to the thread's handler (`ProcessTrace.stopSignal`).

| Member | Type | Description |
|--------|------|-------------|
| `signal` | `DebuggeeSignal` | The signal's number. |
| `code` | `TraceSignalCode` | Its `si_code`: `0` for `kill`, a negative code for `tgkill` and the like, a positive one for a fault the kernel raised. |
| `address` | `RegisterWord` | Its `si_addr`, the address a fault was at, which only a fault's code gives a meaning. |

### TraceEvent

```maxon
enum TraceEvent
	signalStop
	cloneEvent
	otherEvent
end 'TraceEvent'
```

Why a thread stopped: a signal (`signalStop`), the start of a thread (`cloneEvent`), or any other ptrace event (`otherEvent`).

### TraceThreadState

```maxon
union TraceThreadState
	absent
	present(code String)
end 'TraceThreadState'
```

What `/proc` says of one thread: `absent` when the thread is not there, `present(code)` with the thread's record, whose
`code` starts with its state letter. The `code` is empty, and the thread neither has left nor is in any state, where the thread is there and its
record cannot be read, for want of a descriptor or since `/proc` hides the process.

| Method | Returns | Description |
|--------|---------|-------------|
| `hasLeft()` | `bool` | True for `absent` and for a thread that is a zombie (`Z`) or dead (`X`). |
| `isIn(state TraceProcessState)` | `bool` | True for a present thread in that state. |

### TraceProcessState

```maxon
enum TraceProcessState
	running
	uninterruptible
	traceStopped
end 'TraceProcessState'
```

A state a thread can be in: `running` (state `R`), `uninterruptible` (state `D`) or `traceStopped` (state `t`, a thread stopped for
its tracer).

### TraceWaitTarget

```maxon
union TraceWaitTarget
	process(id DebuggeeProcessId)
	thread(id DebuggeeThreadId)
end 'TraceWaitTarget'
```

Whom `ProcessTrace.wait` waits for: any thread of process `id` (`process`), or that thread alone (`thread`).

### MachTask

`MachTask` holds a send right to another process's task and a scratch region. A child that
`StreamingSubprocess.spawnTraceable` starts with `traced` is suspended at its first instruction until its task
is resumed. The task is given only for a program signed with the `get-task-allow` entitlement, which every
program the compiler builds to run itself carries, and to a user who may debug (`sudo DevToolsSecurity -enable`
and the `_developer` group). A `MachThread` is a send right to a thread's port, which the last owner gives back.
Every right a `MachTask` holds is given back by its last owner's drop, the claim of its exceptions included: the drop
puts the task's exception ports back first, then resumes the task and every thread that `suspend` and `suspendThread`
hold. `close()` does the same early.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `MachTask.attach(processId DebuggeeProcessId)` | `MachTask` | `MachError.notAttachable`, `.noScratch` | Take the task of the process. |
| `name()` | `RegisterWord` | — | The name of the task's port in this process, the same for every right this process holds to it at once. |
| `suspend()` | `bool` | — | Hold every thread of the task until `resume`, `close()` or the drop; a task held already stays held as it is. False where the task has ended. |
| `resume()` | `bool` | — | Let the task go: the hold `suspend` made, or where there is none, the suspension a traced child starts in. False where the task has ended. |
| `threads()` | `MachThreadArray` | — | The task's threads now; the kernel's list is given back. |
| `identity(thread MachThread)` | `Option with MachThreadIdentity` | — | The thread's `threadId`, unique while the system runs, and `threadHandle`, the base of its thread-specific data (0 until libpthread has started it); none for a thread that has ended. A thread is named by its id across exceptions: its port's name may change once no right to it is held. |
| `suspendThread(thread MachThread)` | `bool` | — | Hold one thread apart from the task until `resumeThread`, `close()` or the drop; a thread held already stays held as it is. False for a thread that has ended. |
| `resumeThread(thread MachThread)` | `bool` | — | Let a thread `suspendThread` holds go; false where it holds none. |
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
| `close()` | — | — | End the claim, resume the task and every thread it holds, and give back the task and the scratch region. |

### MachError

```maxon
enum MachError implements Error
	notAttachable
	noScratch
	unclaimed
end 'MachError'
```

Why `MachTask.attach` or `claimExceptions()` failed: `notAttachable` (the system refused the task, as `notAttachable()` words
it), `noScratch` (no
pages for the scratch region or the table of holds could be reserved) or `unclaimed` (the task's exception ports could not be set, because the program
has ended).

### MachStateFlavor

```maxon
enum MachStateFlavor
	general
	vector
	debug
end 'MachStateFlavor'
```

A family of a thread's registers, as `MachTask.state` reads them: each a whole number of words, in the layout of its Mach flavor.
`general` is `ARM_THREAD_STATE64`, `vector` is `ARM_NEON_STATE64` and `debug` is `ARM_DEBUG_STATE64`.

### MachExceptionKind

```maxon
enum MachExceptionKind
	badAccess
	badInstruction
	arithmetic
	software
	breakpoint
end 'MachExceptionKind'
```

An exception that a thread of the task raised, as Mach names it: `EXC_BAD_ACCESS` (a load or a store at an address that is not
mapped so; `code` is the kernel's reason and `subcode` the address), `EXC_BAD_INSTRUCTION`, `EXC_ARITHMETIC`, `EXC_SOFTWARE`, and
`EXC_BREAKPOINT` (a `brk`, whose `subcode` is its address, or the end of a single step, whose `subcode` is 0).

| Method | Returns | Description |
|--------|---------|-------------|
| `number()` | `RegisterWord` | The exception's number, as Mach numbers it (`EXC_*`). |

### MachThread

A thread of the task: a send right to its port, which the last owner gives back.

| `MachThread` member | Returns | Description |
|---------------------|---------|-------------|
| `name()` | `RegisterWord` | The name of the thread's port in this process, the same for every right this process holds to it at once. |

### MachThreadIdentity

What the kernel says of a thread: its id, unique and never reused while the system runs, which names it across messages, where
its port's name in this process may change once no right to it is held; and its handle, the base of its thread-specific data
(`tpidrro_el0`), 0 until the thread has run libpthread's start.

| `MachThreadIdentity` member | Type | Description |
|-----------------------------|------|-------------|
| `threadId` | `DebuggeeThreadId` | The thread's id. |
| `threadHandle` | `DebuggeeAddress` | The base of its thread-specific data. |

### MachException

An exception a thread raised, held until `MachTask.reply` answers it: the thread stays stopped until then. A breakpoint's `subcode`
is the address of its `brk`, where the thread's `pc` stands; a finished single step's is 0. One dropped without a `reply` hands the
exception on.

| `MachException` member | Type | Description |
|------------------------|------|-------------|
| `thread` | `MachThread` | The thread that raised it. |
| `kind` | `MachExceptionKind` | What was raised. |
| `code`, `subcode` | `RegisterWord` | The two 64-bit codes of the exception. |

### MachExceptionHandler

A handler of some of a task's exceptions, as `MachTask.exceptionPorts()` reads it. It holds a send right to the port while it is
held.

| `MachExceptionHandler` member | Type | Description |
|-------------------------------|------|-------------|
| `mask` | `RegisterWord` | The `EXC_MASK_*` bits of the exceptions it takes. |
| `portName` | `RegisterWord` | The name in this process of the port they are raised to: 0 for none, `0xFFFFFFFF` for a port that has died. |
| `behavior` | `RegisterWord` | How they are raised, an `EXCEPTION_*` behavior. |
| `flavor` | `RegisterWord` | The thread state sent with them. |

| Function | Returns | Description |
|----------|---------|-------------|
| `machPortNameHeld(name RegisterWord)` | `bool` | Whether this process's port space holds the name: a right's name stays until its last reference is given back, so a name still held once its owner gave everything back is a leaked right. |

| Type | Definition |
|------|------------|
| `MachThreadArray` | `Array with MachThread` |
| `MachRegisterWords` | `Array with RegisterWord` |
| `MachExceptionHandlerArray` | `Array with MachExceptionHandler` |
| `DebuggeeAddress`, `DebuggeeThreadId`, `DebuggeeProcessId`, `TransferByteCount` | `int(0 to u64.max)` |
| `DebuggeeByteCount` | `int(0 to 0x40000000)` |
| `DebuggeeWaitMs` | `int(0 to 0xFFFFFFFF)` |
| `DebuggeeExitCode`, `RegisterWord` | `int(i64.min to i64.max)` |
| `DebuggeeFaultCode`, `Win32ExitCode` | `int(0 to u32.max)` |
| `DebuggeeSignal` | `int(0 to 255)` |
| `TraceSignalCode` | `int(i32.min to i32.max)` |
| `RegisterOffset` | `int(0 to 0xFFFF)` |
| `Win64GprIndex`, `Win64XmmIndex` | `int(0 to 15)` |

## Sampler

A sampling profiler's view of another process, on every native target. `SampledProcess` holds a thread, reads its
registers at the stop and its memory while it is held, and lets it run on; `cycles` reads a thread's CPU time without
stopping it; `SampleTimer` paces the samples. A thread is held through its thread handle on `x64-windows`, its Mach thread
port on `arm64-macos`, and `ptrace` on `arm64-linux` and `x64-linux`. A walk of a held thread's stack reads it through
`read`, with `base` for the thread's local slots.

### SampledProcess

| `SampledProcess` member | Returns | Throws | Description |
|-------------------------|---------|--------|-------------|
| `SampledProcess.open(pid Pid)` | `SampledProcess` | `SamplerError.noSuchProcess`, `.noScratch`, `.notAttachable`, `.ownProcess`, `.threadNotPinned`, `.cycleCounterStood` | Open process `pid` for sampling and reserve its scratch regions. `notAttachable`: the host refused the process to the sampler (macOS its task port, Linux the trace, Windows a handle that reads its memory), as `notAttachable()` words it; `noSuchProcess` where no process runs with the id. `ownProcess`: on Linux, the caller's own process, whose threads Linux lets no process of their group trace. `threadNotPinned`: the calling green thread could not be pinned to its machine, which `ptrace` needs on Linux because it answers only the OS thread that attached, and which the cycle counter's calibration needs on Windows. `cycleCounterStood`: on Windows the calling thread's cycle counter did not advance while it was calibrated. On Linux, a main thread in uninterruptible sleep is waited on for up to 10 seconds and then taken as traceable. |
| `SampledProcess.foreignCodeKeepsTheFrameChain()` | `bool` | — | True on macOS and Linux, where a frame-pointer walk may continue through code outside the sampled program; false on Windows. |
| `SampledProcess.readLimit()` | `RegisterWord` | — | The most bytes one `read` answers. |
| `threads()` | `SampledThreadArray` | — | Open every thread the process has now. Each stays open until `release` or `close`. |
| `release(thread SampledThread)` | — | — | Close one thread this sampler opened, resuming it first where it is held. On Linux the release of a thread whose last hold answered `uninterruptible` or `unreadable` takes back the stop that hold asked for, which can be done only once the thread's wait is over, so it returns then, however long the wait is; where `threads()` handed the thread out more than once, the release of the last does. |
| `cycles(thread SampledThread)` | `SampleReading` | `SamplerError.unknownThread` | The CPU nanoseconds the thread has run, read without stopping it: `thread_info` on macOS, the thread's `/proc` `schedstat` on Linux, and on Windows `QueryThreadCycleTime` over the cycle rate `open` measured against the clock of `Clock.nowNanos()`. `settled` on Windows, whose counter is live, and for a thread that is not running; `running` with the least the thread has run where macOS reports it running (`TH_STATE_RUNNING`) or Linux in state `R`, since each moves a running thread's clock only when it leaves its processor. A held thread is read the same way, reads `settled` and stays held. A reading never falls below the thread's last one. |
| `billedCycles()` | `Option with SampleCycles` | — | The CPU nanoseconds the system has billed the process, every thread it ran, ended ones included: on Windows `QueryProcessCycleTime` over the cycle rate `open` measured; none on Linux and macOS, which bill no process through a handle, and on Windows where the query reads no cycles. |
| `hold(thread SampledThread)` | `SampleHold` | `SamplerError.unknownThread`, `.alreadyHeld`, `.ownProcess` | Stop the thread and keep it stopped until `resume`, reading its registers at the stop. `unknownThread` refuses a thread `threads()` did not hand out or `release` let go; `alreadyHeld` one this sampler holds; `ownProcess` every thread of the caller's own process, since the held thread could hold a lock the caller's next step takes. On Linux a thread in uninterruptible sleep, or one that enters it before its stop, answers `uninterruptible` at once. The stop may then come as the wait ends, and the thread stays stopped until the next call of `threads`, `hold`, `cycles`, `resume`, `modules`, `listedModules` or `release` finds it so and lets it run: after `uninterruptible`, and after `unreadable`, hold the thread again or release it. A thread that is exiting, or exits before its stop or while it stands in it, answers `threadGone`: the kernel stops no exiting thread for its tracer. On Windows a thread whose exit has begun, as the exit of its process begins every thread's, answers `threadGone`: it runs none of its code again, though a suspend and its registers still answer. |
| `read(held HeldThread, address RegisterWord, count RegisterWord)` | `Option with ByteArray` | `SamplerError.unknownThread`, `.notHeld`, `.outOfWindow` | The `count` bytes of the process's memory at `address`, read while `held` is held; none where any of them is unreadable. The bytes are the caller's copy. `notHeld` once the thread is resumed; `outOfWindow` for more than `readLimit()` bytes. |
| `base(held HeldThread)` | `Option with RegisterWord` | `SamplerError.unknownThread`, `.notHeld` | The base the held thread's runtime keys its thread-local slots from: its TEB on Windows, and its pthread's TSD on macOS; none where the system reports none, and on Linux. |
| `exitBegun(held HeldThread)` | `bool` | `SamplerError.unknownThread`, `.notHeld` | Whether the held thread's exit has begun since its hold, as the exit of its process begins every thread's: what is read of it then is what the exit left (on Windows its TEB reads as none), nothing of the stop it was held at. On Windows its exit status is no longer `STILL_ACTIVE`; on Linux it has left the stop it was held in; on macOS the system answers nothing of it. |
| `resume(held HeldThread)` | — | `SamplerError.unknownThread`, `.notHeld` | Let the held thread run again; `notHeld` where it was resumed already. On Linux a thread that a kill took out of its stop may wait uninterruptibly on its way out: the resume waits for it for up to 10 seconds, and its `release` or the `close` for the rest. |
| `modules(started InstantMs, deadlineMs DurationMs)` | `SampledModuleArray` | `SamplerError.noSuchProcess`, `.moduleListUnavailable` | The modules loaded in the process, once its loader has listed them: the module snapshot on Windows once the loader has finished initialising the process, and the dyld image list on macOS once dyld reports libSystem initialised. The list is read every few milliseconds until it is there, the process has ended (`noSuchProcess`) or `deadlineMs` has passed since `started`, a reading of `Clock.nowMs()` (`moduleListUnavailable`), and at least once whatever the deadline, so a loader the host starves or a process that is stopped is waited for as long as the caller's deadline allows. On macOS the list therefore holds every image the loader maps before the program's entry point, and an image whose entry cannot be read is left out, so a process that is exiting can answer a partial list. On Linux, whose images are static, an empty array while the process lives, and `noSuchProcess` once it has ended. |
| `listedModules()` | `SampledModuleArray` | — | The modules the system lists for the process now, as `modules` lists them but with no wait: none while the loader has not listed them, nor for a process whose exit has taken its list, and on Linux, whose images are static. |
| `close()` | — | — | Resume every thread it holds, then close every open thread, the process and the scratch regions. On Linux it detaches every thread it stopped, then unpins the calling green thread; call it on the green thread that opened the sampler. It lets a thread whose last hold answered `uninterruptible` or `unreadable` go as `release` does, so it returns once that thread's wait is over, after every thread it held runs again. A sampler dropped without `close()` does the same in its drop, so a thread it holds is never left stopped. |
| `clone()` | — | — | Panics: a sampler owns one process's handles, so it is held in one place. |

On Linux a `resume`, `release` or `close` of a thread that neither stops, nor waits uninterruptibly, nor exits within 10 seconds
kills its process rather than leave it stopped; the time the thread spends in an uninterruptible wait is not counted. Stderr then carries one line per process:
`sampler: thread <tid> of process <pid> could not be detached within 10000 ms, so the process was killed rather than left stopped`.
A `release` or `close` that still waits for such a wait to end after 10 seconds says so on stderr, once for each thread it waits for, and goes on waiting:
`sampler: thread <tid> of process <pid> could not be detached within 10000 ms, since it is in an uninterruptible wait, whose end the sampler waits for`.
A thread that is exiting, or whose state the sampler cannot read, for want of a descriptor or since `/proc` hides the process, is waited for in the same way, and no
process is killed for it. The line then ends in `since it is exiting, whose end the sampler waits for` or in
`since its state cannot be read, so the sampler waits until it stops`.
Only the OS thread that stopped a thread can let it go. Where another one of the sampler's program did, the process is killed at once:
`sampler: thread <tid> of process <pid> could not be detached, which only the OS thread that seized it can do, so the process was killed rather than left stopped`.
A thread that is no longer traced, as when its process executed another program from another thread, which takes the main thread's id, is not held by
the sampler: letting it go only forgets it, and the process runs on.
A main thread that has exited while other threads of its process run goes at once as well: the process runs on, and its parent learns of its end when it ends,
up to about a second later where the sampler's program waits for nothing but a blocking call. Where the system refuses to watch the process, for want of a
descriptor or on a Linux before 5.4, its parent learns of the end only when the sampler's program ends, and stderr says so:
`sampler: thread <tid> of process <pid> could not be detached, since it has exited, and the system refused a watch for the end of its process, which its parent learns of only once this program ends`.

### SampleHold

```maxon
union SampleHold
	threadGone
	uninterruptible
	unreadable
	held(thread HeldThread)
end 'SampleHold'
```

What `SampledProcess.hold` found of one thread.

| `SampleHold` case | Meaning |
|-------------------|---------|
| `threadGone` | The thread exited or is exiting, or the system refused to stop it. |
| `uninterruptible` | On Linux, the thread is in a wait of the kernel that no stop reaches; it is not held. Hold it again later, or release it: a thread may wait so as it exits, before the system shows its exit, and a hold then answers `threadGone`. |
| `unreadable` | The thread's registers, its vector registers among them, could not be read; it is not held. |
| `held(thread)` | A `HeldThread`, stopped until `resume`. |

### SampleReading

```maxon
union SampleReading
	settled(cycles SampleCycles)
	running(atLeast SampleCycles)
end 'SampleReading'
```

What `SampledProcess.cycles` read of one thread: `settled`, what it has run, or `running`, the least a thread the host reports running has run.

| `SampleReading` member | Type | Description |
|------------------------|------|-------------|
| `leastCycles()` | `SampleCycles` | The nanoseconds the thread has run at least: all of them where the reading is settled. |

### HeldThread

A thread `SampledProcess.hold` stopped, with its registers read at the stop. Its memory is read through `SampledProcess.read`
while it is held.

| `HeldThread` member | Type | Description |
|---------------------|------|-------------|
| `thread` | `SampledThread` | The thread that is held. |
| `registers` | `HeldRegisters` | Its registers at the stop. |

### HeldRegisters

The registers of a held thread, all read at its one stop: its program counter, its general registers by their number on
the processor, `rax` to `r15` in encoding order on x64, and `x0` to `x30` then `sp` on arm64, and the low 64 bits of each
vector register, `xmm0` to `xmm15` on x64 and `v0` to `v31` on arm64.

| `HeldRegisters` member | Returns | Description |
|------------------------|---------|-------------|
| `programCounter` | `RegisterWord` | The program counter. |
| `general` | `HeldRegisterWords` | The general registers, by number. |
| `vectorLows` | `HeldRegisterWords` | The low 64 bits of each vector register, by number: 16 on x64, 32 on arm64. |
| `stackPointer()` | `RegisterWord` | The stack pointer. |
| `framePointer()` | `RegisterWord` | The frame pointer, `rbp` or `x29`. |
| `linkRegister()` | `LinkRegister` | `holds(x30)` on arm64, `absent` on x64. |

### SampledThread

A thread of a sampled process, which `SampledProcess.threads()` opens and `release(thread)` or `close()` closes.

| `SampledThread` member | Type | Description |
|------------------------|------|-------------|
| `id` | `SampledThreadId` | The thread's id. |

### SampledModule

A module loaded in a sampled process, which `SampledProcess.modules` lists. On Windows each UTF-16 unit above ASCII in the name
reads as `?`, and `fileType` is 0; on macOS the name is the last component of the image's path and `fileType` is its Mach-O
header's file type (2 for the executable).

| `SampledModule` member | Type | Description |
|------------------------|------|-------------|
| `base`, `limit` | `RegisterWord` | The address range the module occupies. |
| `name` | `String` | The module's name. |
| `fileType` | `RegisterWord` | The module's file type. |

### LinkRegister

```maxon
union LinkRegister
	absent
	holds(address RegisterWord)
end 'LinkRegister'
```

A held thread's link register: `holds` on arm64, `absent` on x64, which keeps none.

### SampleTimer

| `SampleTimer` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `SampleTimer.create(interval SampleIntervalNanos)` | `SampleTimer` | — | A periodic timer on the clock of `Clock.nowNanos()`, whose first deadline is `interval` after `create`. |
| `wait()` | — | — | Park the calling green thread until the next deadline, as `sleep` parks it, so the other coroutines of its strand (a drain of the sampled child's output started with `async`) run meanwhile: the deadlines are on a grid, `create` plus a whole number of intervals, so the samples keep their rate, and a deadline already passed yields to them instead. Missed deadlines collapse into one: a `wait()` called an interval or more late returns at once a single time, its deadline the latest of the grid that is not after now, and the next is on the grid again. Panics after `close()`. |
| `close()` | — | — | Mark the timer closed. |

### SamplerError

```maxon
enum SamplerError implements Error
	noSuchProcess
	noScratch
	unknownThread
	outOfWindow
	moduleListUnavailable
	notAttachable
	threadNotPinned
	ownProcess
	alreadyHeld
	notHeld
	cycleCounterStood
end 'SamplerError'
```

What the sampler refuses: a process that does not exist (`noSuchProcess`), scratch pages that could not be reserved
(`noScratch`), a thread that `threads()` did not hand out or `release` let go (`unknownThread`), a `read` of more than
`readLimit()` bytes (`outOfWindow`), a module list the loader had not given by the deadline (`moduleListUnavailable`), a process the host will
not let the sampler trace (`notAttachable`), a calling green thread that could not be pinned to its machine
(`threadNotPinned`), the caller's own process, a hold of one of its threads or on Linux its open (`ownProcess`), a hold of a
thread held already (`alreadyHeld`), a read or resume of a thread that is no longer held (`notHeld`), and a Windows cycle
counter that did not advance while it was calibrated (`cycleCounterStood`).

| Method | Returns | Description |
|--------|---------|-------------|
| `message()` | `String` | What was refused, as a sentence a tool prints; for `notAttachable` the host's refusal as `notAttachable()` words it. |

| Type | Definition |
|------|------------|
| `SampleCycles`, `SampledThreadId` | `int(0 to u64.max)` |
| `SampleIntervalNanos` | `int(1 to u64.max)` |
| `HeldRegisterWords` | `Array with RegisterWord` |
| `SampledThreadArray` | `Array with SampledThread` |
| `SampledModuleArray` | `Array with SampledModule` |

The module is declared under `#if not os(Wasi)`, so its names exist on every native target.
