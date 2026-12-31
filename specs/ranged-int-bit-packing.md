---
feature: ranged-int-bit-packing
status: selfhosted
keywords: [array, ranged-int, element-size, stride, bool]
category: memory
---
# Ranged-Int Element Width

## Documentation

An `Array with` a ranged-integer typealias whose range lies within `0 to 255` stores each element in one byte, and so
does an `Array with bool`: no element is narrower than a byte. A wider range takes the first of 2, 4 and 8 bytes that
holds it. The record's `elementSize` is that stride, a positive number, and `int(0 to 3)`, `int(0 to 15)`,
`int(0 to 16)`, `int(0 to 255)` and a range that starts above 0 are all one byte per element.

The stride is transparent to the `get`/`set`/iterate API: the cases below read it through `arr.managed.elementSize()`
and round-trip values across the growth of the array. `.managed` is reachable only from a source file under `stdlib/`
or `runtime/` (E3185), so these cases compile in the library tier (`<!-- tier: stdlib -->`).

## Tests

<!-- test: dynamic-2bit-elements-take-one-byte -->
<!-- tier: stdlib -->
A 2-bit range is stored one byte to an element, and its values read back across the pushes: `0 + 1 + 2 + 3 + 2`.
```maxon
typealias Q = int(0 to 3)

typealias QArray = Array with Q

function main() returns ExitCode
	var a = QArray.create(0)
	a.push(0)
	a.push(1)
	a.push(2)
	a.push(3)
	a.push(2)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	var sum = 0 as ExitCode
	var i = 0 as ElementIndex
	while i < 5 'read'
		let item = a.get(i) as ExitCode
		sum = try sum + item otherwise panic("out of range")
		i = i + 1
	end 'read'
	return sum
end 'main'
```
```exitcode
8
```

<!-- test: dynamic-4bit-elements-take-one-byte -->
<!-- tier: stdlib -->
A nibble range is stored one byte to an element, and the third element reads back whole.
```maxon
typealias N = int(0 to 15)

typealias NArray = Array with N

function main() returns ExitCode
	var a = NArray.create(0)
	a.push(15)
	a.push(1)
	a.push(8)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return a.get(2)
end 'main'
```
```exitcode
8
```

<!-- test: dynamic-1bit-int-elements-take-one-byte -->
<!-- tier: stdlib -->
A range of `0 to 1` is stored one byte to an element, as a `bool` is, and its values read back.
```maxon
typealias U = int(0 to 1)

typealias UArray = Array with U

function main() returns ExitCode
	var a = UArray.create(0)
	a.push(1)
	a.push(0)
	a.push(1)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return a.get(0) + a.get(2)
end 'main'
```
```exitcode
2
```

<!-- test: boundary-16-takes-one-byte -->
<!-- tier: stdlib -->
`0 to 16` is the first range past a nibble, and it is stored as every range here is: one byte to an element.
```maxon
typealias W = int(0 to 16)

typealias WArray = Array with W

function main() returns ExitCode
	var a = WArray.create(0)
	a.push(16)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return a.get(0)
end 'main'
```
```exitcode
16
```

<!-- test: boundary-255-takes-one-byte -->
<!-- tier: stdlib -->
A byte range is stored one byte to an element, and `200 - 100` reads back as 100.
```maxon
typealias Octet = int(0 to 255)

typealias OctetArray = Array with Octet

function main() returns ExitCode
	var a = OctetArray.create(0)
	a.push(200)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	let item = a.get(0) as ExitCode
	return try item - 100 otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: a-nonzero-lower-bound-takes-one-byte -->
<!-- tier: stdlib -->
A range that does not start at 0 is stored one byte to an element, as every range here is.
```maxon
typealias Offset = int(1 to 3)

typealias OffsetArray = Array with Offset

function main() returns ExitCode
	var a = OffsetArray.create(0)
	a.push(2)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return a.get(0)
end 'main'
```
```exitcode
2
```

<!-- test: dynamic-bool-takes-one-byte -->
<!-- tier: stdlib -->
A `bool` array is stored one byte to an element.
```maxon
typealias BoolArray = Array with bool

function main() returns ExitCode
	var a = BoolArray.create(0)
	a.push(true)
	a.push(false)
	a.push(true)
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return 5
end 'main'
```
```exitcode
5
```

<!-- test: grow-keeps-the-byte-stride -->
<!-- tier: stdlib -->
Growing past the first allocation keeps the one-byte stride, and the values written before and after the growth read back: `(39 mod 4) + (2 mod 4)`.
```maxon
typealias Q = int(0 to 3)

typealias QArray = Array with Q

function main() returns ExitCode
	var a = QArray.create(0)
	var i = 0 as ElementIndex
	while i < 40 'fill'
		a.push((i mod 4) as Q)
		i = i + 1
	end 'fill'
	if a.managed.elementSize() != 1 'strideIsOneByte'
		return 99
	end 'strideIsOneByte'
	return (try a.get(39) otherwise 0) + (try a.get(2) otherwise 0)
end 'main'
```
```exitcode
5
```
