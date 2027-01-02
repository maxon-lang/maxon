# Built-in functions and methods

A colon marks an argument label. Pass arguments without a colon by position.
`mutates` and `consumes` before a method describe how it takes its receiver.

## Array

- `static Array.create(count ElementIndex) returns Array` Returns an array of `count` zero-valued elements. The element type must have a zero value unless the count is the literal `0`.

- `static Array.create(count ElementIndex, zeroed: bool) returns Array` With the literal `false`, returns an empty array with room for `count` elements of any type. With the literal `true`, returns the same zero-filled array as `create(count)`.

- `static Array.init(consumes managed __ManagedMemory with Element) returns Array` Returns an array that takes ownership of the managed buffer without copying its elements.

- `static Array.filled(count ElementIndex, consumes value: Element) returns Array where Element implements Copyable` Returns an array of `count` copies of `value`.

- `Array.count() returns Count` Returns the number of elements in the array.

- `Array.isEmpty() returns bool` Returns true if the array has no elements.

- `Array.capacity() returns ReportedCapacity` Returns the number of elements the current buffer can hold before it needs to grow.

- `Array.get(index ElementIndex) returns borrowed Element throws ArrayError` Lends the element at the zero-based index, leaving ownership with the array. Throws `ArrayError.indexOutOfBounds` at or past `count()`.

- `mutates Array.set(index ElementIndex, consumes value: Element) throws ArrayError where Element implements Droppable` Replaces the element at the index and drops the old element. At or past `count()`, drops the supplied value and throws `ArrayError.indexOutOfBounds`.

- `mutates Array.push(consumes value Element)` Appends one element, transferring ownership to the array.

- `mutates Array.append(consumes other Array)` Consumes the other array and moves its elements to the end of this array in order.

- `mutates Array.insert(at ElementIndex, consumes value: Element)` Inserts the value at the given index, shifting later elements right. An index at or past the end appends the value.

- `mutates Array.remove(at ElementIndex) returns Element throws ArrayError` Removes and returns the element at the index, shifting later elements left. Throws `ArrayError.indexOutOfBounds` at or past `count()`.

- `mutates Array.swapRemove(at ElementIndex) returns Element throws ArrayError` Removes and returns the element in constant time by moving the last element into the gap. Throws `ArrayError.indexOutOfBounds` at or past `count()`.

- `mutates Array.pop() returns Element throws ArrayError` Removes and returns the last element. Throws `ArrayError.indexOutOfBounds` if the array is empty.

- `consumes Array.dropEmpty()` Consumes an empty array, even when its elements cannot be dropped. Panics if any elements remain.

- `mutates Array.clear() where Element implements Droppable` Drops every element and keeps the allocated capacity.

- `mutates Array.truncate(newLength ElementIndex) where Element implements Droppable` Drops all elements at or beyond `newLength`. A longer length leaves the array unchanged.

- `mutates Array.reserve(minCapacity ElementIndex)` Makes room for at least `minCapacity` elements without changing the count. Panics if the requested capacity is too large to allocate.

- `mutates Array.resize(newLength ElementIndex) where Element implements Droppable` Sets the length to `newLength`, dropping excess elements or adding zero-valued ones. The element type must have a zero value even when shrinking.

- `Array.slice(start ElementIndex, endIndex: ElementIndex) returns ArrayView with Element throws ArrayError` Returns a read-only view of the elements from `start` up to but excluding `endIndex`, without copying them. Throws `ArrayError.indexOutOfBounds` if the range is reversed or extends past the array.

- `mutates Array.growFilled(newLength ElementIndex, consumes value: Element) where Element implements Copyable` Appends copies of `value` until the array reaches `newLength`. A shorter length leaves the array unchanged.

- `mutates Array.refill(newLength ElementIndex, consumes value: Element) where Element implements Copyable` Drops the current elements and fills the array with `newLength` copies of `value`.

- `Array.contains(element Element) returns bool` Returns true if any element in the array equals the given element.

- `Array.containsSequence(sequence Array) returns bool` Returns true if the sequence occurs contiguously in the array. An empty sequence always matches.

- `Array.equals(other Array) returns bool` Returns true if the arrays have the same length and equal elements at each index.

- `Array.first() returns borrowed Element throws ArrayError` Lends the first element. Throws `ArrayError.indexOutOfBounds` if the array is empty.

- `Array.last() returns borrowed Element throws ArrayError` Lends the last element. Throws `ArrayError.indexOutOfBounds` if the array is empty.

- `Array.readWord64(at Count) returns Word64 throws ArrayError` Returns the 64-bit little-endian word starting at byte offset `at` in the array. Throws `ArrayError.indexOutOfBounds` if any of the 8 bytes fall outside the array.

- `Array.readWord32(at Count) returns Word32 throws ArrayError` Returns the 32-bit little-endian word starting at byte offset `at` in the array. Throws `ArrayError.indexOutOfBounds` if any of the 4 bytes fall outside the array.

- `Array.readWord16(at Count) returns Word16 throws ArrayError` Returns the 16-bit little-endian word starting at byte offset `at` in the array. Throws `ArrayError.indexOutOfBounds` if any of the 2 bytes fall outside the array.

- `mutates Array.writeWord64(at Count, value: Word64) throws ArrayError` Overwrites 8 bytes starting at offset `at` with the word in little-endian order. Throws `ArrayError.indexOutOfBounds` if any of the 8 bytes fall outside the array.

- `mutates Array.writeWord32(at Count, value: Word32) throws ArrayError` Overwrites 4 bytes starting at offset `at` with the word in little-endian order. Throws `ArrayError.indexOutOfBounds` if any of the 4 bytes fall outside the array.

- `mutates Array.writeWord16(at Count, value: Word16) throws ArrayError` Overwrites 2 bytes starting at offset `at` with the word in little-endian order. Throws `ArrayError.indexOutOfBounds` if any of the 2 bytes fall outside the array.

- `mutates Array.appendWord64(value Word64)` Appends the 8 bytes of the word in little-endian order, least significant byte first.

- `mutates Array.appendWord32(value Word32)` Appends the 4 bytes of the word in little-endian order, least significant byte first.

- `mutates Array.appendWord16(value Word16)` Appends the 2 bytes of the word in little-endian order, least significant byte first.

- `mutates Array.appendString(text String)` Appends the UTF-8 bytes of the text. The parts of an interpolated literal are written straight into the array.

- `mutates Array.awaitAny() returns ElementIndex` Waits for a promise to finish and returns the first completed index without consuming any promise. Skips empty slots and panics if the array holds no promise.

- `mutates Array.awaitAnySuccess() returns ElementIndex throws PromiseError where Element implements FallibleAwaitable` Waits for a success and returns the lowest successful index found on the scan. Keeps every promise and throws `PromiseError.noSuccess` if the array is empty or every promise fails.

- `mutates Array.awaitAll()` Consumes every promise in input order. Returns an array of results for work that returns a value. Throws the first error in input order after all work finishes. Fallible work requires Droppable results and errors.

- `mutates Array.awaitAllSettled()` Consumes every fallible promise and returns an array of PromiseOutcome values in input order, or PromiseCompletion values for work with no result.

## ArrayView

- `ArrayView.count() returns Count` Returns the number of elements in the view.

- `ArrayView.isEmpty() returns bool` Returns true if the view has no elements.

- `ArrayView.get(index ElementIndex) returns borrowed Element throws ArrayError` Lends the element for reading at a zero-based index relative to the view. Throws `ArrayError.indexOutOfBounds` at or past the view's count.

- `ArrayView.first() returns borrowed Element throws ArrayError` Lends the first element for reading. Throws `ArrayError.indexOutOfBounds` if the view is empty.

- `ArrayView.last() returns borrowed Element throws ArrayError` Lends the last element for reading. Throws `ArrayError.indexOutOfBounds` if the view is empty.

- `ArrayView.toArray() returns Array with Element where Element implements Copyable` Returns a new array containing copies of the elements in the view, in order.

- `ArrayView.slice(start ElementIndex, endIndex: ElementIndex) returns ArrayView throws ArrayError` Returns a view of the same array from `start` up to but excluding `endIndex`, relative to this view. Throws `ArrayError.indexOutOfBounds` if the range is reversed or extends past this view.

- `ArrayView.equals(other ArrayView) returns bool` Returns true if the views have the same length and equal elements at each index.

- `ArrayView.contains(element Element) returns bool` Returns true if any element in the view equals the given element.

- `ArrayView.readWord64(at Count) returns Word64 throws ArrayError` Returns the 64-bit little-endian word starting at byte offset `at` in the view. Throws `ArrayError.indexOutOfBounds` if any of the 8 bytes fall outside the view.

- `ArrayView.readWord32(at Count) returns Word32 throws ArrayError` Returns the 32-bit little-endian word starting at byte offset `at` in the view. Throws `ArrayError.indexOutOfBounds` if any of the 4 bytes fall outside the view.

- `ArrayView.readWord16(at Count) returns Word16 throws ArrayError` Returns the 16-bit little-endian word starting at byte offset `at` in the view. Throws `ArrayError.indexOutOfBounds` if any of the 2 bytes fall outside the view.

## Table

- `static Table.create() returns Table` Returns an empty table.

- `Table.count() returns Count` Returns the number of elements in the table.

- `Table.isEmpty() returns bool` Returns true if the table has no elements.

- `Table.get(key K) returns borrowed Element` Lends the element for the given key. The compiler must be able to prove that the key belongs to this table.

- `mutates Table.set(key K, consumes value: Element) where Element implements Droppable` Replaces the element for the given key and drops the old element. The compiler must be able to prove that the key belongs to this table.

- `mutates Table.push(consumes value Element) returns K` Adds the element and returns its key, which stays valid for the life of the table.

- `Table.check(key K) returns K throws ArrayError` Returns the given key as a key of this table. Throws `ArrayError.indexOutOfBounds` if the key is at or past the table's count.

- `Table.keys() returns KeyRange with K` Returns the range of all current keys in insertion order. You can add elements while iterating without extending the range.

- `Table.keys(from: K) returns KeyRange with K` Returns the range of keys starting at `from` and ending just before the table's current count.

- `Table.keys(from: K, to: K) returns KeyRange with K` Returns the range of keys from `from` up to but excluding `to`. The compiler must be able to prove `from <= to <= count()`.

- `Table.side(consumes value V) uses V returns SideTable with (K, V) where V implements Copyable` Returns a side table with a copy of `value` for each current key. The side table also keeps the value to fill new entries on extension.

- `mutates Table.reserve(minCapacity ElementIndex)` Makes room for at least `minCapacity` elements without changing the count. Panics if the requested capacity is too large to allocate.

## SideTable

- `SideTable.count() returns Count` Returns the number of keys the side table covers.

- `SideTable.get(key K) returns borrowed Element` Lends the value for the given key. The compiler must be able to prove that the key is below the side table's count.

- `mutates SideTable.set(key K, consumes value: Element) where Element implements Droppable` Replaces the value for the given key and drops the old value. The compiler must be able to prove that the key is below the side table's count.

- `mutates SideTable.extend(to: Table with (K, T)) uses T` Grows the side table to cover any new keys in the given table. Each new entry gets a copy of the original fill value.

## FixedArray

- `static FixedArray.create() returns FixedArray` Returns a zero-filled array of the length specified by the type. The element type must have a zero value.

- `static FixedArray.create(consumes value: Element) returns FixedArray where Element implements Copyable` Returns an array of the length specified by the type, filled with copies of `value`.

- `static FixedArray.create(count ElementIndex) returns FixedArray` Returns a fixed array of `count` zero-valued elements. A constant count becomes part of the result type.

- `static FixedArray.create(count ElementIndex, consumes value: Element) returns FixedArray where Element implements Copyable` Returns a fixed array of `count` copies of `value`. A constant count becomes part of the result type.

- `FixedArray.count() returns Count` Returns the fixed number of elements in the array.

- `FixedArray.get(index ElementIndex) returns borrowed Element throws ArrayError` Lends the element at the zero-based index. Throws `ArrayError.indexOutOfBounds` at or past the fixed length.

- `mutates FixedArray.set(index ElementIndex, consumes value: Element) throws ArrayError where Element implements Droppable` Replaces the element at the index and drops the old element. At or past the fixed length, drops the supplied value and throws `ArrayError.indexOutOfBounds`.

- `mutates FixedArray.refill(consumes value Element) where Element implements Copyable` Replaces every element with a copy of `value`, keeping the same length.

## String

- `String.byteLength() returns Count` Returns the number of UTF-8 bytes in the string.

- `String.byteAt(index Count) returns Byte` Returns the byte at the zero-based offset index. Panics if index is at or beyond the byte length.

- `String.readWord64(at Count) returns Word64 throws StringError` Returns the 8 bytes starting at the given byte offset as a little-endian word. Throws StringError.invalidIndex if the full word does not fit.

- `String.readWord32(at Count) returns Word32 throws StringError` Returns the 4 bytes starting at the given byte offset as a little-endian word. Throws StringError.invalidIndex if the full word does not fit.

- `String.readWord16(at Count) returns Word16 throws StringError` Returns the 2 bytes starting at the given byte offset as a little-endian word. Throws StringError.invalidIndex if the full word does not fit.

- `String.sliceBytes(start Count, endPos: Count) returns borrowed String` Returns a borrowed view of the bytes from start up to but excluding endPos. Panics if start exceeds endPos or endPos exceeds the byte length.

- `String.toByteArray() returns ByteArray` Returns a new array containing a copy of the string's UTF-8 bytes.

- `static String.from(bytes ByteArray) returns String` Returns a string by copying the bytes without validating them as UTF-8.

- `String.byteAtOrPanic(index Count) returns Byte` Returns the byte at the zero-based offset index. Panics if index is at or beyond the byte length.

- `String.bytes() returns ByteView` Returns a view for iterating over the string's UTF-8 bytes.

- `String.codepoints() returns CodepointView` Returns a view for iterating over the string's Unicode code points. A byte that starts no well-formed UTF-8 sequence is U+FFFD.

- `String.utf16() returns UTF16View` Returns a view for iterating over the string's UTF-16 code units. A byte that starts no well-formed UTF-8 sequence is U+FFFD.

- `String.isEmpty() returns bool` Returns true if the string has no bytes.

- `String.isAscii() returns bool` Returns true if every byte in the string is below 128.

- `String.equals(other String) returns bool` Returns true if both strings have identical bytes.

- `String.count() returns Count` Returns the number of grapheme clusters in the string.

- `String.contains(needle String) returns bool` Returns true if the string contains the bytes of needle. An empty needle always matches.

- `String.startsWith(prefix String) returns bool` Returns true if the string begins with the bytes of prefix.

- `String.endsWith(suffix String) returns bool` Returns true if the string ends with the bytes of suffix.

- `String.findFirst(needle String) returns StringIndex throws StringError` Returns the index of the first occurrence of needle's bytes, or the start index for an empty needle. Throws StringError.notFound if there is no match.

- `String.findLast(needle String) returns StringIndex throws StringError` Returns the index of the last occurrence of needle's bytes, or the end index for an empty needle. Throws StringError.notFound if there is no match.

- `String.indexAfter(idx StringIndex) returns StringIndex throws StringError` Returns the next grapheme boundary after idx. Throws StringError.invalidIndex if idx is at or beyond the end of the string.

- `String.startIndex() returns StringIndex` Returns the index of the first grapheme cluster, equal to the end index for an empty string.

- `String.endIndex() returns StringIndex` Returns the index one past the last grapheme cluster.

- `String.slice(start StringIndex, endIndex: StringIndex) returns borrowed String` Returns a borrowed view from start up to but excluding endIndex. Panics if the byte offsets are reversed or extend past the string.

- `String.sliceLength(start StringIndex, length: Count) returns borrowed String` Returns a borrowed view of up to length grapheme clusters from start, stopping at the end of the string. Panics if start is past the end.

- `String.replace(old String, with: String) returns String` Returns a copy with every non-overlapping occurrence of old replaced by the supplied text. If old is empty, the copy is unchanged.

- `String.replaceFirst(old String, with: String) returns String` Returns a copy with the first occurrence of old replaced by the supplied text. If old is empty, the copy is unchanged.

- `String.toLower() returns String` Returns a copy with ASCII letters A through Z converted to lowercase and all other bytes unchanged.

- `String.toUpper() returns String` Returns a copy with ASCII letters a through z converted to uppercase and all other bytes unchanged.

- `String.charAt(idx StringIndex) returns Character` Returns the grapheme cluster starting at `idx`, or a zero-byte character at the end index. Panics if the byte offset is past the end of the string.

- `String.containsCharacter(character Character) returns bool` Returns true if the string contains the character's UTF-8 byte sequence.

## Word64

- `Word64.byteSwapped() returns Word64` Returns the word with its 8 bytes in reverse order.

## Word32

- `Word32.byteSwapped() returns Word32` Returns the word with its 4 bytes in reverse order.

## Word16

- `Word16.byteSwapped() returns Word16` Returns the word with its 2 bytes in reverse order.

## ByteView

- `ByteView.createIterator() returns ByteIterator throws IterationError` Returns an iterator positioned at the first byte. Throws IterationError.exhausted if the view is empty.

- `ByteView.count() returns Count` Returns the number of bytes in the view.

## ByteIterator

- `ByteIterator.current() returns Byte` Returns the current byte without advancing the iterator.

- `mutates ByteIterator.advance() throws IterationError` Moves to the next byte. Throws IterationError.exhausted if the iterator is already at the last byte.

## CodepointView

- `CodepointView.createIterator() returns CodepointIterator throws IterationError` Returns an iterator positioned at the first Unicode code point. Throws IterationError.exhausted if the view is empty.

- `CodepointView.count() returns Count` Returns the number of Unicode code points in the view.

## CodepointIterator

- `CodepointIterator.current() returns Codepoint` Returns the current Unicode code point without advancing the iterator.

- `mutates CodepointIterator.advance() throws IterationError` Moves to the next Unicode code point. Throws IterationError.exhausted if the iterator is already at the last Unicode code point.

## Utf16View

- `UTF16View.createIterator() returns UTF16Iterator throws IterationError` Returns an iterator positioned at the first UTF-16 code unit. Throws IterationError.exhausted if the view is empty.

- `UTF16View.count() returns Count` Returns the number of UTF-16 code units in the view.

## Utf16Iterator

- `UTF16Iterator.current() returns CodeUnit16` Returns the current UTF-16 code unit without advancing the iterator.

- `mutates UTF16Iterator.advance() throws IterationError` Moves to the next UTF-16 code unit. Throws IterationError.exhausted if the iterator is already at the last UTF-16 code unit.

## Character

- `Character.byteLength() returns Count` Returns the number of UTF-8 bytes in the character.

- `Character.bytes() returns ByteView` Returns a view for iterating over the character's UTF-8 bytes.

- `Character.codepoints() returns CodepointView` Returns a view for iterating over the character's Unicode code points. A byte that starts no well-formed UTF-8 sequence is U+FFFD.

- `Character.codepoint() returns Codepoint` Returns the first Unicode code point of the grapheme cluster: U+FFFD for a byte that starts no well-formed UTF-8 sequence, and 0 for the zero-byte character.

- `Character.asciiValue() returns AsciiValue throws CharacterError` Returns the ASCII value of a single-byte ASCII character. Throws CharacterError.notAscii for any other character.

- `Character.equals(other Character) returns bool` Returns true if both characters have identical UTF-8 bytes.

- `Character.advanceBy(n CodepointDelta) returns Character` Returns the character obtained by moving n Unicode scalar values from the first code point, skipping surrogates. Panics if the step leaves the scalar range.

- `static Character.fromCodepoint(cp Codepoint) returns Character` Returns the character encoded by the given Unicode code point. Panics if the code point is a surrogate.

## StringIndex

- `StringIndex.charIndex() returns Count` Returns the zero-based grapheme position of this index.

- `StringIndex.bytePos() returns Count` Returns the zero-based UTF-8 byte offset of this index.

## Functions

- `freeze(consumes x T) uses T returns frozen with T where T implements Droppable` Moves x into an immutable value that multiple threads can share.

- `share(x T) uses T returns T` Returns another owner of the same frozen value without copying its contents.

- `thaw(x frozen with T) uses T returns T where T implements Copyable` Returns an owned, mutable deep copy of the frozen contents.

- `trunc(value float) returns int` or `trunc(value int) returns int` Truncates a float toward zero to FullRangeInt. Handle overflow with 'try trunc(x) otherwise …' unless the constant or declared float range proves the result fits. NaN and infinities overflow. An integer argument keeps its value and type.

- `round(value float) returns float` Rounds value to the nearest integer as a float of its precision. Halfway cases round to even.

- `floor(value float) returns float` Rounds value toward negative infinity to the nearest whole number as a float of its precision.

- `ceil(value float) returns float` Rounds value toward positive infinity to the nearest whole number as a float of its precision.

- `sqrt(value float) returns float` Returns the square root of value as a float of its precision. Negative inputs give NaN.

- `abs(value float) returns float` Returns the absolute value as a float of its precision.

- `min(value float, other float) returns float` or `min(value int, other int) returns int` Returns the smaller of value and other. The result is an int for two integers and a float otherwise, a float32 where one of them is a float32.

- `max(value float, other float) returns float` or `max(value int, other int) returns int` Returns the larger of value and other. The result is an int for two integers and a float otherwise, a float32 where one of them is a float32.

- `exchange(mutates place T, consumes value: T) uses T returns T` Moves value into place and returns the previous value without dropping it.

- `reply.later() returns Reply with T` Defers the current message's reply and returns a Reply to answer later. Dropping it unanswered fails the sender's await with serviceStopped.

## CommandLine

- `static CommandLine.args() returns StringArray` Returns a fresh array of command-line arguments with the program path first.

## Process

- `static Process.environmentVariable(name String) returns String throws ProcessIntrospectionError` Returns the named environment variable's value, including an empty string if set to one. Throws variableUnset if the name is absent.

- `static Process.id() returns Pid` Returns the current process ID.

- `static Process.setExitCode(code ExitCode)` Sets the exit code to use when main returns. The last code set takes precedence over main's return value.

- `static Process.exit(code ExitCode)` Ends the process immediately with the given code, skipping drops and any remaining work.

## Clock

- `static Clock.nowNanos() returns InstantNanos` Returns a high-resolution clock reading in nanoseconds for measuring elapsed time.

## Scheduler

- `static Scheduler.processorCount() returns WorkerCount` Returns the number of processors the scheduler uses, including any override from MAXON_MAX_PROCS.

- `static Scheduler.yield()` Lets waiting coroutines on the caller's strand run first, or yields to other runnable green threads. Returns promptly if none are ready.

- `static Scheduler.pinToMachine() returns bool` Pins the calling green thread to its current OS thread and returns true on success. Each pin needs a matching unpin. A green thread that finishes with a pin ends its OS thread, so that no other green thread runs on what it changed of that thread.

- `static Scheduler.unpinFromMachine()` Releases one pin, freeing the green thread to move after the last release. The runtime aborts if the caller holds no pin.

- `static Scheduler.pinDepth() returns Count` Returns the number of pins the calling green thread holds on its OS thread.

- `static Scheduler.currentMachine() returns Count` Returns the number of the OS thread running the caller, starting at 1.

- `static Scheduler.machineCpuCount() returns Count` Returns the logical processor count, at least 1, regardless of MAXON_MAX_PROCS.

- `static Scheduler.counters() returns SchedulerCounters` Returns the scheduler's event counts since program start. Each counter is read separately.

- `static Scheduler.quiesce() returns Count` Waits until no other work can run and returns the number of other live green threads and behaviours. A second simultaneous waiter triggers runtime abort 123.

## Service

- `T.handle.requestStop()` Asks the service for the end its stop policy declares, and returns without waiting.

- `T.handle.stopped() returns Promise with void` Returns a promise that completes when the service ends, or immediately if it has already ended.

- `T.handle.post(consumes message T.Message) returns services.PostedMessage` Consumes a message that needs no reply and returns a PostedMessage for later delivery to this service.

- `T.handle.notifyStopped(consumes message services.PostedMessage)` Consumes a PostedMessage and queues it for its destination when this service ends, or immediately if it has already ended.

- `T.handle.isStopRequested() returns bool` Returns true once a stop has been requested or the service has ended. Queued messages may still be running.

## ServiceOwner

- `consumes T.owner.stop()` Consumes the owner and asks the service for the end it declares. In a task, returns once the service has ended.

## Promise

- `consumes Promise.cancel() where T implements Droppable, E implements Droppable` Consumes the promise, waits for completion and drops the result. Prevents an unstarted coroutine from running and ends a running coroutine's sleeps early.

- `Promise.isComplete() returns bool` Returns whether the promise has finished without waiting or consuming it.

- `mutates Promise.wait(deadline WaitDeadline) returns bool` Returns true when the promise finishes, including failure, or false if the deadline expires first. Keeps the promise and its loans. Expiry leaves the work running.

- `Promise.requestCancel()` Asks a coroutine to finish early without waiting or consuming its promise. Awaiting still gives the coroutine's result.

## Reply

- `consumes Reply.answer(consumes value T)` Consumes the deferred reply and delivers value to the waiting sender without blocking. Drops value if the sender discarded the reply.

## __DebugStream

- `static __DebugStream.nameId(name String) returns Count` Returns the program's ID for a string literal without interpolation. Identical names share an ID and the empty name has ID 0.

- `static __DebugStream.enabled() returns bool` Returns true when the program was built with --debugstream and a monitor is attached.

- `static __DebugStream.phaseBegin(nameId int, unitId int)` Records the start of the named phase for this unit when the debug stream is enabled.

- `static __DebugStream.phaseEnd(nameId int, unitId int)` Records the end of the named phase for this unit when the debug stream is enabled.

- `static __DebugStream.event(nameId int, category int, level int, unitId int, first int, second int)` Records a named event with its category, level, unit and two integer arguments when the debug stream is enabled.

- `static __DebugStream.text(category int, level int, unitId int, message String)` Logs a message with its category, level and unit when the debug stream is enabled. Copies at most 65,496 bytes.
