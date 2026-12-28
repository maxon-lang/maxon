"""Writes shapes.obj, an object of x64 with the shapes that no compiler here writes into a small one: a section's name as an
offset in base 64, a count of relocations in the first of them, associative COMDATs that hang on each other in a chain, and a
weak external. In this folder, with LLVM 21.1.5:
    python shapes.py
    llvm-lib /OUT:shapes.lib shapes.obj
"""
import struct

CODE_COMDAT = 0x60501020
TABLE_COMDAT = 0x40301040
CONSTANTS = 0x40300040
OVERFLOWN_DATA = 0xC1400040
ANY, ASSOCIATIVE = 2, 5
ADDR64, ADDR32NB = 1, 3
EXTERNAL, STATIC, WEAK_EXTERNAL = 2, 3, 105
ALIAS = 3

strings = bytearray()


def string_at(name):
    at = 4 + len(strings)
    strings.extend(name.encode() + b"\0")
    return at


def symbol_name(name):
    if len(name) <= 8:
        return name.encode().ljust(8, b"\0")
    return struct.pack("<II", 0, string_at(name))


def symbol(name, value, section, storage, aux=b""):
    return symbol_name(name) + struct.pack("<IhHBB", value, section, 0, storage, len(aux) // 18) + aux


def definition(number, selection):
    return struct.pack("<IHHIHB3x", 0, 0, 0, 0, number, selection)


def relocation(at, index, kind):
    return struct.pack("<IIH", at, index, kind)


# The first string stands at offset 4, which "//AAAAAE" says in base 64.
assert string_at(".rdata$shapes_long_name") == 4

# The places in the symbol table: each section's symbol takes its own entry and its definition's.
TEXT, XDATA, PDATA, FUNCTION = 0, 2, 4, 6

sections = [
    (b".text$a", CODE_COMDAT, b"\xc3", b"", 0),
    (b".xdata$a", TABLE_COMDAT, b"\1\0\0\0", b"", 0),
    (b".pdata$a", TABLE_COMDAT, bytes(12), relocation(0, FUNCTION, ADDR32NB) + relocation(4, FUNCTION, ADDR32NB) + relocation(8, XDATA, ADDR32NB), 3),
    (b"//AAAAAE", CONSTANTS, b"long", b"", 0),
    (b".data", OVERFLOWN_DATA, bytes(16), relocation(3, 0, 0) + relocation(0, FUNCTION, ADDR64) + relocation(8, FUNCTION, ADDR64), 0xFFFF),
]

symbols = [
    symbol(".text$a", 0, 1, STATIC, definition(0, ANY)),
    symbol(".xdata$a", 0, 2, STATIC, definition(1, ASSOCIATIVE)),
    symbol(".pdata$a", 0, 3, STATIC, definition(2, ASSOCIATIVE)),
    symbol("shapes_function", 0, 1, EXTERNAL),
    symbol("shapes_alias", 0, 0, WEAK_EXTERNAL, struct.pack("<II10x", FUNCTION, ALIAS)),
    symbol("shapes_table", 0, 5, EXTERNAL),
]

headers = bytearray()
bodies = bytearray()
start = 20 + 40 * len(sections)
for name, flags, data, relocations, count in sections:
    data_at = start + len(bodies)
    bodies += data
    relocations_at = start + len(bodies) if relocations else 0
    bodies += relocations
    headers += struct.pack("<8sIIIIIIHHI", name, 0, 0, len(data), data_at, relocations_at, 0, count, 0, flags)

table = b"".join(symbols)
head = struct.pack("<HHIIIHH", 0x8664, len(sections), 0, start + len(bodies), len(table) // 18, 0, 0)

with open("shapes.obj", "wb") as out:
    out.write(head + headers + bodies + table + struct.pack("<I", 4 + len(strings)) + strings)
