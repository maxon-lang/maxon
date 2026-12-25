---
feature: seeded-random
status: stable
keywords: [random, seed, SeededRandom, RandomSource, RandomStreams, split, shuffle, PCG]
category: stdlib
---

# `SeededRandom` — random numbers that a seed decides

## Documentation

| Call | Meaning |
|---|---|
| `SeededRandom.create(seed)` | the generator of a `RandomDraw` seed, which SplitMix64 spreads over 128 bits of state |
| `SeededRandom.fromState(high, low: low)` | the generator at that 128-bit state |
| `random.draw()` | the next 64 bits |
| `random.bytes(count)` | each draw's eight bytes from the least significant, the last draw's cut short |
| `random.split()` | a `RandomStreams`, keyed by two draws |
| `streams.at(index)` | the `SeededRandom` of that index, the same however often it is asked for |

The algorithm is PCG with 128 bits of state and the DXSM output. The sequence of a seed is the same on every target
and in every release. It can be worked out from what it gives, so it is never for a key, a nonce or a token.

`Random`, the operating system's source, and `SeededRandom` both implement `RandomSource`, which requires `draw` and
`bytes` and gives each of them:

| Call | Meaning |
|---|---|
| `source.below(bound)` | a `RandomDraw` in `0 upto bound`, each value as likely |
| `source.between(low, high: high)` | a `RandomInteger` from `low` to `high`, both included; a panic where `low` is above `high` |
| `source.fraction()` | a multiple of 2^-53 in `[0, 1)` |
| `source.choose(items)` | an element lent to be read, each as likely; `ArrayError.indexOutOfBounds` and no draw for an empty array |
| `source.shuffle(items)` | the elements of an array in a random order, none copied |

An element of any type is lent by `items.get` at the index that `source.below(count)` gives.

## Tests

<!-- test: seeded-random.from-state-gives-the-reference-words -->
The first eight words of two states, as the reference implementation of the algorithm gives them.
```maxon
function report(mutates random SeededRandom)
	for _ in 0 upto 8 'each'
		print("{random.draw()}\n")
	end 'each'
end 'report'

function main() returns ExitCode
	var small = SeededRandom.fromState(1, low: 2)
	report(small)
	var large = SeededRandom.fromState(0xdeadbeefcafef00d, low: u64.max)
	report(large)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
14192431797130687760
11371241257079532652
14470142590855381128
14694613213362438554
4321634407747778896
760102831717374652
9221744211007427193
8289669384274456462
9974708671888460678
6610939637352267952
944549660226278310
8153486513005096300
7031168023859524477
2378247039832747640
4007209134304236254
7132381679426447858
```

<!-- test: seeded-random.create-expands-a-seed-by-splitmix64 -->
The state of a seed is the first two outputs of SplitMix64 from it, high then low: for seed 1234567 those are the
published 6457827717110365317 and 3203168211198807973.
```maxon
function report(seed RandomDraw)
	var random = SeededRandom.create(seed)
	print("{seed}: {random.draw()} {random.draw()} {random.draw()} {random.draw()}\n")
end 'report'

function main() returns ExitCode
	report(0)
	report(42)
	report(1234567)
	report(u64.max)
	var created = SeededRandom.create(1234567)
	var stated = SeededRandom.fromState(6457827717110365317, low: 3203168211198807973)
	for _ in 0 upto 100 'each'
		if created.draw() != stated.draw() 'differ'
			return 1
		end 'differ'
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0: 12793767235706928017 15493630809740327473 5810455242343868007 16915281961964284328
42: 7046028031539883035 2740678567969595752 6059814440279151476 1012964583168413006
1234567: 8210885136925051251 1747093470038346184 9159135772057020076 10872305183559252197
18446744073709551615: 7220711353426380827 5364219027483645067 18410867703065930944 14585927452343291372
```

<!-- test: seeded-random.below-gives-the-pinned-values -->
Bounds that are and are not powers of two, up to the largest. A bound of 1 takes a draw too, so the word after the
last bound tells how many were taken.
```maxon
typealias Bounds = Array with RandomBound

function main() returns ExitCode
	var random = SeededRandom.create(42)
	let bounds = [6, 10, 1000, 8, 13835058055282163712, 18446744073709551615, 9223372036854775809, 1] as Bounds
	for bound in bounds 'each'
		print("{random.below(bound)} ")
	end 'each'
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 328 6 11101269970833929659 4195893895042900290 338872863405730710 0 next 10150241916356858465
```

<!-- test: seeded-random.below-rejects-exactly-the-biased-tail -->
A source that hands out chosen words. `below` takes `word * bound` as a 128-bit product and draws again exactly where
the low half is under `2^64 mod bound`: 1 for a bound of 3, 4 for 6, `2^63 - 1` for `2^63 + 1` and `2^62 - 1` for
`3 * 2^62 + 1`. Each line is a bound and a first word, the value, and the draws taken; the second word is `u64.max`,
which is never rejected. A power of two masks the word.
```maxon
typealias Words = Array with RandomDraw

typealias Taken = int(0 to 2)

type Chosen implements RandomSource
	var words as Words
	export var taken as Taken

	static function create(consumes words Words) returns Chosen
		return Self{words: words, taken: 0}
	end 'create'

	function draw(mutates self) returns RandomDraw
		let word = try self.words.get(self.taken as ElementIndex) otherwise panic("Chosen: more draws than words")
		self.taken = try self.taken + 1 otherwise panic("Chosen: more draws than words")
		return word
	end 'draw'

	function bytes(mutates self, count RandomByteCount) returns ByteArray
		panic("Chosen: {count} bytes asked of a source of words")
	end 'bytes'
end 'Chosen'

function report(bound RandomBound, word RandomDraw)
	var words = Words.create(0)
	words.push(word)
	words.push(u64.max)
	var source = Chosen.create(words)
	let value = source.below(bound)
	print("{bound} {word}: {value} {source.taken}\n")
end 'report'

function main() returns ExitCode
	report(3, word: 0)
	report(3, word: 12297829382473034411)
	report(3, word: 6148914691236517206)
	report(6, word: 0)
	report(6, word: 9223372036854775808)
	report(6, word: 3074457345618258603)
	report(6, word: 12297829382473034411)
	report(6, word: 6148914691236517206)
	report(6, word: 1)
	report(9223372036854775809, word: 0)
	report(9223372036854775809, word: 18446744073709551613)
	report(9223372036854775809, word: 9223372036854775806)
	report(9223372036854775809, word: 18446744073709551615)
	report(9223372036854775809, word: 9223372036854775808)
	report(9223372036854775809, word: 1)
	report(13835058055282163713, word: 0)
	report(13835058055282163713, word: 13835058055282163710)
	report(13835058055282163713, word: 18446744073709551615)
	report(13835058055282163713, word: 13835058055282163712)
	report(13835058055282163713, word: 1)
	report(8, word: 18446744073709551607)
	report(1, word: 0)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 0: 2 2
3 12297829382473034411: 2 1
3 6148914691236517206: 1 1
6 0: 5 2
6 9223372036854775808: 5 2
6 3074457345618258603: 5 2
6 12297829382473034411: 5 2
6 6148914691236517206: 2 1
6 1: 0 1
9223372036854775809 0: 9223372036854775808 2
9223372036854775809 18446744073709551613: 9223372036854775808 2
9223372036854775809 9223372036854775806: 9223372036854775808 2
9223372036854775809 18446744073709551615: 9223372036854775808 1
9223372036854775809 9223372036854775808: 4611686018427387904 1
9223372036854775809 1: 0 1
13835058055282163713 0: 13835058055282163712 2
13835058055282163713 13835058055282163710: 13835058055282163712 2
13835058055282163713 18446744073709551615: 13835058055282163712 1
13835058055282163713 13835058055282163712: 10376293541461622784 1
13835058055282163713 1: 0 1
8 18446744073709551607: 7 1
1 0: 0 1
```

<!-- test: seeded-random.below-fills-every-bucket-alike -->
Draws below 3, 6 and 1000 at a fixed seed. A bucket of `n` draws below `b` holds `n / b` on average with a standard
deviation under `sqrt(n / b)`; every bucket is within six of them.
```maxon
typealias DrawCount = int(0 to 100000)

typealias Buckets = Array with DrawCount

function outside(mutates random SeededRandom, bound RandomBound, draws DrawCount, least DrawCount, most DrawCount) returns bool
	var buckets = Buckets.create(0)
	buckets.resize(bound as ElementIndex)
	for _ in 0 upto draws 'eachDraw'
		let value = random.below(bound) as ElementIndex
		let tally = try buckets.get(value) otherwise panic("a value below the bound")
		try buckets.set(value, value: try tally + 1 otherwise panic("more draws than were made")) otherwise panic("a value below the bound")
	end 'eachDraw'
	for tally in buckets 'eachBucket'
		if tally < least or tally > most 'far'
			print("below {bound}: a bucket of {tally}\n")
			return true
		end 'far'
	end 'eachBucket'
	return false
end 'outside'

function main() returns ExitCode
	var random = SeededRandom.create(2024)
	if outside(random, bound: 3, draws: 30000, least: 9400, most: 10600) then return 1
	if outside(random, bound: 6, draws: 60000, least: 9400, most: 10600) then return 2
	if outside(random, bound: 1000, draws: 100000, least: 40, most: 160) then return 3
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: seeded-random.between-gives-the-pinned-values -->
Both ends are included: a range of one value, small and negative ranges, every integer there is, every one but the
largest, and ranges wider than `i64.max`.
```maxon
function main() returns ExitCode
	var random = SeededRandom.create(42)
	print("{random.between(-10, high: 40)} ")
	print("{random.between(1, high: 6)} ")
	print("{random.between(5, high: 5)} ")
	print("{random.between(i64.min, high: i64.max)} ")
	print("{random.between(i64.min, high: 9223372036854775806)} ")
	print("{random.between(-1, high: i64.max)} ")
	print("{random.between(i64.min, high: 0)} ")
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 1 5 -8210407453686362802 -6152034582380462897 7400846647222619772 -7125425089333325663 next 677745726811461421
```

<!-- test: seeded-random.between-reaches-both-ends -->
A thousand draws from -1 to 1 give each of the three, and nothing else.
```maxon
function main() returns ExitCode
	var random = SeededRandom.create(5)
	var low = false
	var middle = false
	var high = false
	for _ in 0 upto 1000 'each'
		let value = random.between(-1, high: 1)
		if value == -1 'atLow'
			low = true
		end 'atLow' else if value == 0 'atMiddle'
			middle = true
		end 'atMiddle' else if value == 1 'atHigh'
			high = true
		end 'atHigh' else 'outside'
			return 1
		end 'outside'
	end 'each'
	return 0 if low and middle and high else 2
end 'main'
```
```exitcode
0
```

<!-- test: seeded-random.between-an-empty-range-panics -->
The panic names both ends.
```maxon
function main() returns ExitCode
	var random = SeededRandom.create(1)
	print("{random.between(5, high: 4)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at RandomSource.maxon: RandomSource.between: the range from 5 to 4 is empty
```

<!-- test: seeded-random.fraction-gives-the-pinned-bits -->
The top 53 bits of a draw times `2^-53`, by the bits of the float.
```maxon
function main() returns ExitCode
	var random = SeededRandom.create(42)
	for _ in 0 upto 5 'each'
		print("{Math.bitsOf(random.fraction() as FullRangeFloat)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4600552506667456586
4594520908118601040
4599589407457241028
4588074606841797648
4595166726256305564
```

<!-- test: seeded-random.choose-gives-the-pinned-elements -->
Eight elements of ten, and the word after them.
```maxon
typealias Names = Array with String

function main() returns ExitCode
	var random = SeededRandom.create(42)
	let names = ["ant", "bee", "cat", "dog", "eel", "fox", "gnu", "hen", "ibis", "jay"] as Names
	for _ in 0 upto 8 'each'
		print("{try random.choose(names) otherwise panic("ten names")} ")
	end 'each'
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
dog bee dog ant bee ibis cat ant next 13286178221859410550
```

<!-- test: seeded-random.choose-reaches-every-element-about-equally -->
50,000 choices among five: each is expected 10,000 times with a standard deviation of 89, and each is within six of them.
```maxon
typealias Place = int(0 to 4)

typealias Places = Array with Place

typealias ChoiceTally = int(0 to 50000)

typealias Tallies = Array with ChoiceTally

function main() returns ExitCode
	var random = SeededRandom.create(123)
	let places = [0, 1, 2, 3, 4] as Places
	var tallies = Tallies.create(0)
	tallies.resize(5)
	for _ in 0 upto 50000 'eachChoice'
		let chosen = try random.choose(places) otherwise panic("five places")
		let tally = try tallies.get(chosen as ElementIndex) otherwise panic("a tally for each place")
		try tallies.set(chosen as ElementIndex, value: try tally + 1 otherwise panic("more choices than were made")) otherwise panic("a tally for each place")
	end 'eachChoice'
	for tally in tallies 'eachPlace'
		if tally < 9463 or tally > 10537 'far'
			print("a place came {tally} times\n")
			return 1
		end 'far'
	end 'eachPlace'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: seeded-random.choose-from-an-empty-array-throws-and-draws-nothing -->
The error is the one `get` throws, and the next draw is the seed's first.
```maxon
typealias Names = Array with String

function main() returns ExitCode
	var random = SeededRandom.create(42)
	let none = Names.create(0)
	let chosen = try random.choose(none) otherwise (error) 'empty'
		print("{error.name} next {random.draw()}\n")
		return 0
	end 'empty'
	print("chose {chosen}\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
indexOutOfBounds next 7046028031539883035
```

<!-- test: seeded-random.choose-lends-an-element-that-cannot-be-copied-while-the-source-draws-on -->
The element is the array's and not the source's, so the source may draw while it is read. A type parameter bounded by the
interface lends as the type does.
```maxon
typealias CardRank = int(0 to 20)

type Card is noncopyable
	export var rank as CardRank

	static function create(rank CardRank) returns Card
		return Self{rank: rank}
	end 'create'
end 'Card'

typealias Deck = Array with Card

function show(deck Deck, mutates source R) uses R where R implements RandomSource
	let card = try source.choose(deck) otherwise panic("a deck of five")
	let other = try source.choose(deck) otherwise panic("a deck of five")
	let drawn = source.below(10)
	print("{card.rank} {other.rank} {drawn}\n")
end 'show'

function main() returns ExitCode
	var deck = Deck.create(0)
	for rank in 10 upto 15 'eachRank'
		deck.push(Card.create(rank as CardRank))
	end 'eachRank'
	var random = SeededRandom.create(42)
	show(deck, source: random)
	let card = try random.choose(deck) otherwise panic("a deck of five")
	print("{random.below(10)} {card.rank}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
11 10 3
1 10
```

<!-- test: seeded-random.an-array-is-not-changed-while-a-chosen-element-is-read -->
```maxon
typealias Names = Array with String

function main() returns ExitCode
	var names = ["ant", "bee"] as Names
	var random = SeededRandom.create(42)
	let chosen = try random.choose(names) otherwise panic("two names")
	names.push("cat")
	print("{chosen}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:8:2: 'names' is lent to 'chosen', which is still used at line 9, so 'names' cannot be changed or moved here; copy what 'chosen' is bound to with '.clone()', or change it after the last use of 'chosen'
```

<!-- test: seeded-random.an-element-that-cannot-be-copied-is-lent-at-a-drawn-index -->
`get` at an index below the count lends an element of any type.
```maxon
typealias CardRank = int(0 to 20)

type Card is noncopyable
	export var rank as CardRank

	static function create(rank CardRank) returns Card
		return Self{rank: rank}
	end 'create'
end 'Card'

typealias Deck = Array with Card

function show(deck Deck, mutates source SeededRandom)
	let count = try deck.count() as RandomBound otherwise panic("an empty deck")
	let card = try deck.get(source.below(count) as ElementIndex) otherwise panic("an index below the count")
	print("{card.rank} ")
end 'show'

function main() returns ExitCode
	var deck = Deck.create(0)
	for rank in 10 upto 15 'eachRank'
		deck.push(Card.create(rank as CardRank))
	end 'eachRank'
	var random = SeededRandom.create(42)
	for _ in 0 upto 6 'eachPick'
		show(deck, source: random)
	end 'eachPick'
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
11 10 11 10 10 14 next 4195893895042900291
```

<!-- test: seeded-random.shuffle-gives-the-pinned-order -->
Elements that cannot be copied are moved. An array of fewer than two elements takes no draw.
```maxon
typealias CardRank = int(0 to 10)

type Card is noncopyable
	export var rank as CardRank

	static function create(rank CardRank) returns Card
		return Self{rank: rank}
	end 'create'
end 'Card'

typealias Deck = Array with Card

function main() returns ExitCode
	var deck = Deck.create(0)
	for rank in 0 upto 10 'each'
		deck.push(Card.create(rank as CardRank))
	end 'each'
	var random = SeededRandom.create(42)
	random.shuffle(deck)
	for card in deck 'each'
		print("{card.rank} ")
	end 'each'
	print("next {random.draw()}\n")

	var none = Deck.create(0)
	var one = Deck.create(0)
	one.push(Card.create(7))
	var untouched = SeededRandom.create(42)
	untouched.shuffle(none)
	untouched.shuffle(one)
	print("{none.count()} {one.count()} next {untouched.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 2 5 9 7 6 0 4 1 3 next 10150241916356858465
0 1 next 7046028031539883035
```

<!-- test: seeded-random.shuffle-gives-every-order-about-equally -->
24000 shuffles of four elements: each of the 24 orders is expected 1000 times with a standard deviation of 31, and
each is within six of them.
```maxon
typealias Place = int(0 to 3)

typealias Places = Array with Place

typealias OrderCode = int(0 to 255)

typealias OrderTally = int(0 to 24000)

typealias Tallies = Map with (OrderCode, OrderTally)

function main() returns ExitCode
	var random = SeededRandom.create(99)
	var tallies = Tallies.create()
	for _ in 0 upto 24000 'eachShuffle'
		var places = [0, 1, 2, 3] as Places
		random.shuffle(places)
		var code = 0 as OrderCode
		for place in places 'eachPlace'
			code = try code * 4 + place otherwise panic("four places of two bits")
		end 'eachPlace'
		let tally = try tallies.get(code) otherwise 0
		tallies.upsert(code, value: try tally + 1 otherwise panic("more shuffles than were made"))
	end 'eachShuffle'
	print("{tallies.count()} orders\n")
	for (code, tally) in tallies 'eachOrder'
		if tally < 814 or tally > 1186 'far'
			print("order {code} came {tally} times\n")
			return 1
		end 'far'
	end 'eachOrder'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
24 orders
```

<!-- test: seeded-random.bytes-are-the-draws-from-the-least-significant -->
Counts of nothing, less than a word, a word, and a word and a part. `bytes(0)` draws nothing, and the rest of a word
cut short is not used again.
```maxon
typealias Counts = Array with RandomByteCount

function main() returns ExitCode
	var random = SeededRandom.create(42)
	let counts = [0, 3, 8, 13] as Counts
	for count in counts 'each'
		let drawn = random.bytes(count)
		var hex = ""
		for byte in drawn 'eachByte'
			hex = "{hex}{byte:02x}"
		end 'eachByte'
		print("{drawn.count()} [{hex}]\n")
	end 'each'
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 []
3 [1b2c61]
8 [68a15a07a3d80826]
13 [74139f8d20c918544e0dcee5eb]
next 3071337454474312912
```

<!-- test: seeded-random.split-gives-the-pinned-streams -->
The first draw of the streams of some indexes. A split takes two draws of the generator, and an index gives the same
stream however often it is asked for.
```maxon
typealias Indexes = Array with ElementIndex

function main() returns ExitCode
	var random = SeededRandom.create(42)
	let streams = random.split()
	let indexes = [0, 1, 2, 1000, u64.max] as Indexes
	for index in indexes 'each'
		var own = streams.at(index)
		var again = streams.at(index)
		let first = own.draw()
		if again.draw() != first then return 1
		print("{first}\n")
	end 'each'
	print("next {random.draw()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3951795844066529153
16266992796313539129
10856026001776049124
6399483595422617387
4270025654557735662
next 6059814440279151476
```

<!-- test: seeded-random.split-streams-start-apart -->
10,000 streams have different first draws, and the first draws of neighbouring indexes differ in 32 of their 64 bits
on average: 9999 pairs differ in 319,968 bits with a standard deviation of 400, and the total is within six of them.
These catch a broken mix; they do not prove the streams independent.
```maxon
typealias Seen = Set with RandomDraw

typealias BitTally = int(0 to 640000)

function differingBits(a RandomDraw, b RandomDraw) returns BitTally
	var left = a xor b
	var count = 0 as BitTally
	while left != 0 'eachOne'
		left = left and ((left - 1) as RandomDraw)
		count = try count + 1 otherwise panic("a word has 64 bits")
	end 'eachOne'
	return count
end 'differingBits'

function main() returns ExitCode
	var random = SeededRandom.create(3)
	let streams = random.split()
	var seen = Seen.create()
	var zeroth = streams.at(0)
	var previous = zeroth.draw()
	seen.insert(previous)
	var differing = 0 as BitTally
	for index in 1 upto 10000 'eachStream'
		var own = streams.at(index as ElementIndex)
		let first = own.draw()
		if seen.contains(first) then return 1
		seen.insert(first)
		differing = try differing + differingBits(previous, b: first) otherwise panic("more bits than the pairs have")
		previous = first
	end 'eachStream'
	if differing < 317568 or differing > 322368 'far'
		print("{differing} bits differ\n")
		return 2
	end 'far'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: seeded-random.two-splits-and-their-parent-differ -->
A split moves the generator on, so a second split gives other streams, and neither gives the parent's numbers.
```maxon
function main() returns ExitCode
	var random = SeededRandom.create(7)
	let first = random.split()
	let second = random.split()
	var one = first.at(0)
	var two = second.at(0)
	let parent = random.draw()
	let ofFirst = one.draw()
	let ofSecond = two.draw()
	if parent == ofFirst or parent == ofSecond or ofFirst == ofSecond then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: seeded-random.a-parallel-loop-gives-the-results-of-a-plain-loop -->
Each iteration takes the generator of its index, so which processor runs it, and when, changes nothing.
```maxon
typealias SimulationSum = bits(64)

typealias Totals = Array with SimulationSum

function simulate(mutates random SeededRandom) returns SimulationSum
	var total = 0 as SimulationSum
	for _ in 0 upto 100 'eachStep'
		total = total + (random.draw() as SimulationSum)
	end 'eachStep'
	return total
end 'simulate'

function main() returns ExitCode
	var random = SeededRandom.create(11)
	let streams = random.split()
	var together = Totals.create(0)
	together.resize(200)
	var inTurn = Totals.create(0)
	parallel (i, total) in together.enumerated() 'eachIteration'
		var own = streams.at(i)
		total = simulate(own)
	end 'eachIteration'
	for i in 0 upto 200 'eachIndex'
		var own = streams.at(i as ElementIndex)
		inTurn.push(simulate(own))
	end 'eachIndex'
	var checksum = 0 as SimulationSum
	for i in 0 upto 200 'compare'
		let value = try together.get(i) otherwise panic("200 totals")
		if value != (try inTurn.get(i) otherwise panic("200 totals")) then return 1
		checksum = checksum xor value
	end 'compare'
	print("{checksum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2955471043798460614
```

<!-- test: seeded-random.one-function-takes-either-source -->
A function bounded by `RandomSource` takes the operating system's source and a seeded one.
```maxon
function inRange(mutates source R) uses R returns bool where R implements RandomSource
	for _ in 0 upto 100 'each'
		if source.below(6) >= 6 then return false
		let degrees = source.between(-10, high: 40)
		if degrees < -10 or degrees > 40 then return false
		let part = source.fraction()
		if part < 0.0 or part >= 1.0 then return false
		if source.bytes(5).count() != 5 then return false
	end 'each'
	return true
end 'inRange'

function main() returns ExitCode
	var system = Random.create()
	if not inRange(system) then return 1
	var seeded = SeededRandom.create(system.draw())
	if not inRange(seeded) then return 2
	return 0
end 'main'
```
```exitcode
0
```
