"""The shared check_names section of the tar and zip specs: text and test vectors.

sections(fmt) and vectors(fmt), with fmt "tar" or "zip". The expected answers in the
table below are written by hand from the rule; nothing here computes them.
"""
import json
import re

_FORMATS = ("tar", "zip")

_SHORT = {
    "E": "Empty", "A": "Absolute", "P": "Parent", "B": "Backslash", "D": "Drive",
    "N": "Nul", "Dev": "DeviceName", "W": "WindowsName", "L": "LinkLeaves",
    "T": "ThroughLink", "Dup": "Duplicate",
}


def _f(name):
    return ("File", name, None)


def _d(name):
    return ("Directory", name, None)


def _s(name, target):
    return ("Symlink", name, target)


def _h(name, target):
    return ("HardLink", name, target)


def _k(kind, name):
    return (kind, name, None)


# (key, formats, entries, expected, tags). An expected item is a string of short flag
# names separated by spaces. A dict gives the answer per format where they differ.
_B = ("tar", "zip")
_T = ("tar",)
_Z = ("zip",)

_TABLE = [
    ("plain", _B, [_d(b"d/"), _f(b"d/f"), _s(b"d/s", b"f")], ["", "", ""], ["sound"]),
    ("no-entries", _B, [], [], ["sound", "edge"]),
    ("special-kinds", _T, [_k("CharDevice", b"c"), _k("BlockDevice", b"b"), _k("Fifo", b"p"), _h(b"h", b"c")],
     ["", "", "", ""], ["sound", "kinds"]),
    ("root-dir", _B, [_d(b"./")], [""], ["empty", "near-miss"]),
    ("root-file", _B, [_f(b".")], ["E"], ["empty"]),
    ("empty-name", _B, [_f(b"")], ["E"], ["empty"]),
    ("empty-name-dir", _B, [_d(b"")], ["E"], ["empty"]),
    ("empty-target", _B, [_s(b"s", b"")], ["E"], ["empty"]),
    ("absolute", _B, [_f(b"/etc/x")], ["A"], ["absolute"]),
    ("root-slash", _B, [_f(b"/")], ["E A"], ["empty", "absolute", "order"]),
    ("parent", _B, [_f(b"a/../b")], ["P"], ["parent"]),
    ("parent-near", _B, [_f(b"..a"), _f(b"b/..c/d")], ["", ""], ["parent", "near-miss"]),
    ("parent-trailing-dots", _B, [_f(b"a.."), _f(b"...")], ["W", "W"], ["parent", "windows-name", "near-miss"]),
    ("dot-and-slashes", _B, [_f(b"a/./b"), _f(b"c//d"), _d(b"./e/")], ["", "", ""], ["near-miss"]),
    ("backslash", _B, [_f(b"a\\b")], ["B"], ["backslash"]),
    ("backslash-target", _B, [_s(b"s", b"a\\b")], ["B"], ["backslash"]),
    ("backslash-parent", _B, [_f(b"a\\..")], ["B W"], ["backslash", "windows-name", "order"]),
    ("drive", _B, [_f(b"C:x"), _f(b"z:/y")], ["D W", "D W"], ["drive"]),
    ("drive-near", _B, [_f(b"1:x"), _f(b"cc:x"), _f(b"./c:x")], ["W", "W", "W"], ["drive", "near-miss"]),
    ("nul", _B, [_f(b"a\x00b")], ["N"], ["nul"]),
    ("nul-target", _B, [_s(b"s", b"a\x00")], ["N"], ["nul"]),
    ("device", _B, [_f(b"CON"), _f(b"d/aux/f"), _d(b"Prn/"), _f(b"CONIN$"), _f(b"conout$")],
     ["Dev", "Dev", "Dev", "Dev", "Dev"], ["device-name"]),
    ("device-suffix", _B, [_f(b"nul.txt"), _f(b"Com1 .log"), _f(b"lpt9.tar.gz")], ["Dev", "Dev", "Dev"], ["device-name"]),
    ("device-superscript", _B, [_f(b"COM\xc2\xb9"), _f(b"lpt\xc2\xb2.x"), _f(b"Lpt\xc2\xb3")],
     ["Dev", "Dev", "Dev"], ["device-name"]),
    ("device-near", _B, [_f(b"COM10"), _f(b"COM0"), _f(b"CONSOLE"), _f(b"COM")], ["", "", "", ""],
     ["device-name", "near-miss"]),
    ("device-near-place", _B, [_f(b" CON"), _f(b"a.con"), _f(b"xNUL"), _f(b"COM\xb9")], ["", "", "", ""],
     ["device-name", "near-miss"]),
    ("device-colon-space", _B, [_f(b"d/con:x"), _f(b"aux ")], ["Dev W", "Dev W"],
     ["device-name", "windows-name", "order"]),
    ("windows-chars", _B, [_f(b"a<"), _f(b"a>"), _f(b"b:c/d"), _f(b"ab:"), _f(b'"'), _f(b"a|b"), _f(b"a?"), _f(b"*")],
     ["W", "W", "D W", "W", "W", "W", "W", "W"], ["windows-name"]),
    ("control", _B, [_f(b"a\x01"), _f(b"d\x1f/f")], ["W", "W"], ["windows-name"]),
    ("trailing", _B, [_f(b"a."), _f(b"a "), _f(b"d./f")], ["W", "W", "W"], ["windows-name"]),
    ("windows-near", _B, [_f(b".a"), _f(b" a"), _f(b"a b"), _f(b"a\x7f"), _f(b"\xff\xfe")], ["", "", "", "", ""],
     ["windows-name", "near-miss"]),
    ("target-not-judged", _B, [_s(b"s", b"con"), _s(b"t", b"a?/b.")], ["", ""], ["device-name", "windows-name", "near-miss"]),
    ("link-absolute", _B, [_s(b"s", b"/etc"), _s(b"t", b"c:x")], ["L", "L"], ["link-leaves"]),
    ("link-to-root", _B, [_s(b"a/b/s", b"../.."), _s(b"a/b/t", b".././../x"), _s(b"u", b".")], ["", "", ""],
     ["link-leaves", "near-miss"]),
    ("link-past-root", _B, [_s(b"a/b/s", b"../../.."), _s(b"t", b"..")], ["L", "L"], ["link-leaves"]),
    ("link-depth-dots", _B, [_s(b"./a//s", b"../.."), _s(b"./t", b"./..")], ["L", "L"], ["link-leaves"]),
    ("link-up-after-down", _B, [_s(b"a/s", b"b/.."), _s(b"a/t", b"../b/../c")], ["L", "L"], ["link-leaves"]),
    ("hard-plain", _T, [_f(b"a/f"), _h(b"h", b"a/f"), _h(b"b/i", b"h")], ["", "", ""], ["hard-link", "near-miss"]),
    ("hard-absolute", _T, [_h(b"h", b"/a"), _h(b"i", b"c:a")], ["L", "W L"], ["hard-link", "link-leaves", "windows-name"]),
    ("hard-parent", _T, [_h(b"d/h", b"../f"), _h(b"i", b"a/../f")], ["L", "L"], ["hard-link", "link-leaves"]),
    ("under-link", _B, [_s(b"d", b"e"), _f(b"d/f"), _s(b"d/s", b"x"), _f(b"d/a/b")], ["", "T", "T", "T"],
     ["through-link"]),
    ("deep-link", _B, [_s(b"a/d", b"."), _f(b"a/d/f"), _f(b"a/f")], ["", "T", ""], ["through-link"]),
    ("same-name-after-link", _B, [_s(b"s", b"t"), _f(b"s")], ["", {"tar": "T", "zip": "T Dup"}], ["through-link"]),
    ("dir-after-link", _B, [_s(b"s", b"t"), _d(b"s/")], ["", {"tar": "T", "zip": "T Dup"}], ["through-link"]),
    ("link-after-link", _B, [_s(b"s", b"t"), _s(b"s", b"u")], ["", {"tar": "", "zip": "Dup"}],
     ["through-link", "near-miss"]),
    ("still-a-link", _B, [_s(b"s", b"t"), _s(b"s", b"u"), _f(b"s/f")], ["", {"tar": "", "zip": "Dup"}, "T"],
     ["through-link"]),
    ("link-after-child", _B, [_f(b"d/f"), _s(b"d", b"e")], ["", ""], ["through-link", "near-miss"]),
    ("not-a-component-prefix", _B, [_s(b"d", b"e"), _f(b"dd/f"), _f(b"a/d/f")], ["", "", ""], ["through-link", "near-miss"]),
    ("through-dots", _B, [_s(b"./a//b", b"c"), _f(b"a/./b/f")], ["", "T"], ["through-link"]),
    ("case", _B, [_s(b"Dir", b"e"), _f(b"dIR/f"), _f(b"DIR")], ["", "T", "T"], ["through-link", "case"]),
    ("case-not-ascii", _B, [_s(b"\xc3\x89", b"e"), _f(b"\xc3\xa9/f")], ["", ""], ["through-link", "case", "near-miss"]),
    ("root-link", _B, [_s(b".", b"a"), _f(b"b")], ["E", "T"], ["empty", "through-link"]),
    ("hard-to-link", _T, [_s(b"d/s", b".."), _h(b"h", b"d/s")], ["", "T"], ["hard-link", "through-link"]),
    ("hard-through-link", _T, [_s(b"d", b"e"), _h(b"h", b"D/f")], ["", "T"], ["hard-link", "through-link"]),
    ("hard-before-link", _T, [_h(b"h", b"s"), _s(b"s", b"t")], ["", ""], ["hard-link", "through-link", "near-miss"]),
    ("same-name", _T, [_f(b"a"), _f(b"a")], ["", ""], ["sound", "edge"]),
    ("duplicate", _Z, [_f(b"a"), _f(b"a"), _f(b"a")], ["", "Dup", "Dup"], ["duplicate"]),
    ("duplicate-spelling", _Z, [_f(b"a/b"), _f(b"./a//b")], ["", "Dup"], ["duplicate"]),
    ("duplicate-dir-file", _Z, [_d(b"a/"), _f(b"a"), _d(b"a/")], ["", "Dup", "Dup"], ["duplicate"]),
    ("duplicate-dirs", _Z, [_d(b"a/"), _d(b"a/"), _d(b"./a/")], ["", "", ""], ["duplicate", "near-miss"]),
    ("duplicate-near", _Z, [_f(b"a"), _f(b"A"), _f(b"a "), _f(b"a/a")], ["", "", "W", ""], ["duplicate", "near-miss"]),
    ("order-name", _B, [_f(b"/../a\\b/nul/?\x00")], ["A P B N Dev W"], ["order"]),
    ("order-empty-link", _B, [_s(b"/.", b"")], ["E A"], ["order"]),
    ("order-all", _B, [_s(b"c:", b"x"), _s(b"c:/../aux/\\\x00", b"/")], ["D W", "P B D N Dev W L T"], ["order"]),
    ("order-duplicate", _Z, [_s(b"a./s", b"t"), _f(b"a./s")], ["W", "W T Dup"], ["order", "duplicate"]),
    # New rows go at the end, so that the ids of the rows above stay.
    ("link-root-dir", _B, [_s(b".", b"a"), _d(b"./")], ["E", {"tar": "T", "zip": "T Dup"}],
     ["empty", "through-link", "edge"]),
    ("dup-root", _Z, [_d(b"./"), _f(b".")], ["", "E Dup"], ["duplicate", "empty", "edge"]),
    ("fold-range", _B, [_s(b"aZ", b"t"), _f(b"Az/f"), _s(b"q[@", b"t"), _f(b"q{`/f"), _s(b"\xc9", b"t"), _f(b"\xe9/f")],
     ["", "T", "", "", "", ""], ["through-link", "case", "near-miss"]),
    ("root-dir-absolute", _B, [_d(b"/")], ["A"], ["empty", "absolute", "near-miss"]),
    ("null-target", _B, [_s(b"s", None)], ["E"], ["empty", "edge"]),
    ("lpt0", _B, [_f(b"LPT0")], [""], ["device-name", "near-miss"]),
    ("hard-over-link", _T, [_s(b"s", b"t"), _h(b"s", b"f")], ["", "T"], ["hard-link", "through-link"]),
    ("hard-windows", _T, [_s(b"d/s", b".."), _h(b"h", b"d/s.")], ["", "W"], ["hard-link", "windows-name"]),
    ("hard-device", _T, [_h(b"h", b"d/NUL.txt"), _h(b"i", b"aux:")], ["Dev", "Dev W"],
     ["hard-link", "device-name", "windows-name"]),
]


def _rows(fmt):
    rows = [row for row in _TABLE if fmt in row[1]]
    return [("check-names-%03d" % (i + 1),) + row for i, row in enumerate(rows)]


def vectors(fmt):
    """The check_names vectors of one format, as dicts, in stable order."""
    assert fmt in _FORMATS
    out = []
    for vid, _key, _formats, entries, expected, tags in _rows(fmt):
        assert len(entries) == len(expected)
        args = []
        for kind, name, target in entries:
            entry = {"name_hex": name.hex(), "kind": kind}
            if target is not None:
                entry["link_target_hex"] = target.hex()
            args.append(entry)
        result = []
        for item in expected:
            if isinstance(item, dict):
                item = item[fmt]
            result.append([_SHORT[s] for s in item.split()])
        out.append({"id": vid, "function": "check_names", "input": {"args": {"entries": args}},
                    "expected": {"result": result}, "tags": list(tags)})
    return out


# ---------------------------------------------------------------- text

def _render(template, fmt):
    """Keep the lines of one format and put vector ids in place of [[key]].

    A line that starts with "T|" is for tar only, "Z|" for zip only.
    """
    ids = {row[1]: row[0] for row in _rows(fmt)}
    lines = []
    for line in template.strip("\n").split("\n"):
        if line[:2] in ("T|", "Z|"):
            if line[0] != ("T" if fmt == "tar" else "Z"):
                continue
            line = line[2:]
        line = re.sub(r"\[\[([a-z0-9-]+)\]\]", lambda m: "`%s`" % ids[m.group(1)], line)
        assert len(line) <= 500 and line.isascii(), line
        lines.append(line)
    return "\n".join(lines) + "\n"


_TYPES = """
### NameEntry

```pseudocode
type NameEntry = {
  name: Bytes,          // the entry's name, as the archive holds it
T|  kind: String,         // "File", "HardLink", "Symlink", "CharDevice", "BlockDevice", "Directory" or "Fifo"
Z|  kind: String,         // "File", "Directory" or "Symlink"
T|  link_target: Bytes?,  // for "HardLink" and "Symlink"; null for every other kind
Z|  link_target: Bytes?,  // for "Symlink": the entry's content; null for every other kind
}
```

The kinds are those of the entries `read` returns.
Z|A zip symbolic link stores its target as its content, so the caller passes that content as `link_target`.

In a test vector an entry is an object with `name_hex`, `kind` and, for a link only, `link_target_hex`. A missing field and `null` mean the same.
A link whose target is `null` counts as a link with a target of zero bytes.

### NameFlag

```pseudocode
type NameFlag =
  | Empty          // nothing to create: no bytes, or no component
  | Absolute       // the name begins with "/"
  | Parent         // the name has a ".." component
  | Backslash      // a backslash in the name or the link target
  | Drive          // the name begins with a drive letter and ":"
  | Nul            // a zero byte in the name or the link target
  | DeviceName     // a component is a Windows device name
  | WindowsName    // a component Windows refuses or alters
  | LinkLeaves     // the link's target can lead outside the directory
  | ThroughLink    // the entry goes through, or replaces, an earlier symbolic link
Z|  | Duplicate      // an earlier entry has the same name
```

A flag is written in JSON as its name, a string.
"""

_FUNCTION = """
### check_names

```pseudocode
check_names(entries: [NameEntry]) -> [[NameFlag]]
```

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `entries` | [NameEntry] | yes | The entries of one archive, in archive order |

**Returns:** One list of flags for each entry, in the same order. A list holds each flag at most once, in the order of the `NameFlag` type. An empty list means that no flag applies. There are no errors. The names are not changed.

**Terms:**

- Names and targets are byte strings. They are not decoded as text.
- The **components** of a name or target are the pieces between `/` bytes (0x2F), without the pieces that are empty or `.`. No other byte separates components. So `./a//b/` has the components `a` and `b`, and `./` has none.
- A **drive prefix** is an ASCII letter (`A`-`Z`, `a`-`z`) followed by `:`, as the first two bytes.
- **Ignoring ASCII case** means that the bytes 0x41-0x5A equal the bytes 0x61-0x7A. All other bytes must be equal.
- A list of components is a **prefix** of another when the other begins with all of its components, in order. It is a **proper prefix** when the other is also longer. The empty list is a prefix of every list.

**Algorithm:** go through `entries` in order. For each entry, test every flag below on its own, and add each one whose condition holds, in this order.

1. `Empty`: the name has zero bytes; or the entry is a link and its target is `null` or has zero bytes; or the name has no component and the kind is not `Directory`.
2. `Absolute`: the name begins with `/`.
3. `Parent`: a component of the name is `..`.
4. `Backslash`: the name or the link target holds the byte 0x5C.
5. `Drive`: the name begins with a drive prefix.
6. `Nul`: the name or the link target holds the byte 0x00.
T|7. `DeviceName`: for a component of the name, or of the target of a `HardLink`, take the bytes before its first `.` or `:` (the whole component when it has neither) and remove the trailing spaces (0x20). The result, ignoring ASCII case, is one of:
Z|7. `DeviceName`: for a component of the name, take the bytes before its first `.` or `:` (the whole component when it has neither) and remove the trailing spaces (0x20). The result, ignoring ASCII case, is one of:
   - `CON`, `PRN`, `AUX`, `NUL`, `CONIN$`, `CONOUT$`;
   - `COM` or `LPT` followed by exactly one of the digits `1` to `9`;
   - `COM` or `LPT` followed by exactly one superscript 1, 2 or 3 in UTF-8 (the bytes `c2 b9`, `c2 b2`, `c2 b3`).
T|8. `WindowsName`: a component of the name, or of the target of a `HardLink`, other than `..` holds a byte from 0x01 to 0x1F or one of `< > : " | ? *`, or ends with `.` or a space.
Z|8. `WindowsName`: a component of the name other than `..` holds a byte from 0x01 to 0x1F or one of `< > : " | ? *`, or ends with `.` or a space.
9. `LinkLeaves`, for links only:
   - A `Symlink`: the target begins with `/` or a drive prefix; or a `..` component of the target comes after a component that is not `..`; or the number of `..` components at the start of the target is greater than the depth of the link. The **depth** is the number of components of the link's own name minus one, and 0 for a name with no component.
T|   - A `HardLink`: the target begins with `/` or a drive prefix, or any component of it is `..`.
10. `ThroughLink`: there is an EARLIER entry of kind `Symlink` whose name, compared component by component and ignoring ASCII case,
    - is a proper prefix of this entry's name; or
T|    - equals this entry's name, and this entry is not a `Symlink`; or
Z|    - equals this entry's name, and this entry is not a `Symlink`.
T|    - is a prefix of this entry's link target (equal to it included), and this entry is a `HardLink`.

    Every earlier `Symlink` entry counts, whatever its own flags are and whatever entries followed it. A later entry of the same name does not undo it.
Z|11. `Duplicate`: the components of the name equal, byte for byte, the components of an earlier entry's name, and the two entries are not both of kind `Directory`.

T|The target of a `HardLink` is a name in the archive, so rules 7 and 8 judge it as they judge names. The target of a `Symlink` is not judged by them.
The reason for the rule on `..` in a symbolic link's target: a component before the `..` may itself be a link, and then `..` does not lead back to where the path was.
T|The reason for the last part of rule 10: a hard link to a symbolic link is a second symbolic link with the same target text at another depth, where that text can lead elsewhere.

**Guarantee.** Take an archive in which no entry has `Empty`, `Absolute`, `Parent`, `Backslash`, `Drive`, `Nul`, `LinkLeaves` or `ThroughLink`. Extract its entries in archive order into an empty directory, on a file system that compares names as bytes or ignoring ASCII case only.
Then nothing is created or written outside that directory, and no symbolic link made by the extraction leads outside it.
This rests on the names and links of the archive alone: links that are already on the disk are the extractor's matter.
On a file system that folds or normalises other characters, as those of Windows and macOS do, it holds only when, besides, no entry's name or link target holds a byte above 0x7F as soon as the archive has a `Symlink`.
T|On Windows, also require that no entry has `DeviceName` or `WindowsName`, and that no `Symlink` target has a component, other than `..`, that ends with `.` or a space: Windows alters such a component.
T|Not covered are a second, short name that a file system gives a file, and a `Symlink` target that names a Windows device.
T|Devices and FIFOs are not covered either: `CharDevice`, `BlockDevice` and `Fifo` entries are judged by their names alone, and writing to one that an earlier entry created is not writing to a file.
T|So the guarantee holds only when the archive has no such entry, or the extractor creates none.
Z|On Windows, also require that no entry has `DeviceName` or `WindowsName`, and that no link target has a component, other than `..`, that ends with `.` or a space: Windows alters such a component.
Z|Not covered are a second, short name that a file system gives a file, and a link target that names a Windows device.
"""

_CONTRACTS = """
### check_names()

**MUST:**

1. MUST return exactly one list for each entry, in the order of the entries.
2. MUST order the flags of a list as the `NameFlag` type does, without repetition.
3. MUST test every flag, even when another flag already applies.
4. MUST work on the bytes of names and targets, and MUST NOT decode, normalise or change them before testing.
5. MUST judge `ThroughLink` from earlier entries only.
6. MUST NOT read the file system: the result depends only on `entries`.
Z|7. MUST judge `Duplicate` from earlier entries only, so the first entry of a name never has it.

**SHOULD:**

1. A caller that extracts to disk SHOULD call `check_names` on all entries before it creates anything, and refuse the archive when a flag that matters on its system is present or another condition of the guarantee is not met.
2. A caller SHOULD NOT repair a flagged name (for example by removing `..`) and extract it under the new name.
3. A caller SHOULD extract into a new or empty directory, or check for itself the links that are already there.
"""

_EDGE = """
- `./` as a `Directory` is the root of the extraction and has no flag ([[root-dir]]). `.` as a `File` is `Empty` ([[root-file]]). A name of zero bytes is `Empty` for a directory too ([[empty-name-dir]]).
- `/` as a file is both `Empty` and `Absolute` ([[root-slash]]).
- `..a` has no flag ([[parent-near]]). `a..` and `...` have no `Parent`, but they end with a dot and so are `WindowsName` ([[parent-trailing-dots]]).
- `a\\..` is one component, so it is not `Parent`. It is `Backslash` and `WindowsName` ([[backslash-parent]]).
- Every name with a drive prefix also has `WindowsName`, because of the `:` ([[drive]]). `./c:x` has `WindowsName` but not `Drive`: the name does not begin with the letter ([[drive-near]]).
- `nul.txt` is a `DeviceName`; `COM0`, `COM10`, `CONSOLE` and ` CON` are not ([[device-suffix]], [[device-near]], [[device-near-place]]).
T|- The target of a symbolic link is not tested for `DeviceName` or `WindowsName` ([[target-not-judged]]). The target of a hard link is ([[hard-windows]], [[hard-device]]).
Z|- A link target is not tested for `DeviceName` or `WindowsName` ([[target-not-judged]]).
- From `a/b/s`, the target `../..` leads to the root and has no flag; `../../..` is `LinkLeaves` ([[link-to-root]], [[link-past-root]]).
- `b/..` is `LinkLeaves`, although it looks as if it ends where it began ([[link-up-after-down]]).
T|- A hard link target is read from the root of the archive, not from the directory of the link, so it may hold no `..` at all ([[hard-parent]]).
- A link that comes after the entry below it does not flag that entry, and has no flag itself ([[link-after-child]]).
- A symbolic link may replace a symbolic link of the same name without `ThroughLink` ([[link-after-link]]). The name stays a link for all later entries ([[still-a-link]]).
- A symbolic link whose name has no component is `Empty`, and every later entry is `ThroughLink`, except a symbolic link whose name has no component either ([[root-link]], [[link-root-dir]]).
T|- A hard link to an earlier symbolic link is `ThroughLink` ([[hard-to-link]]). A hard link to a name that becomes a link only later is not ([[hard-before-link]]).
T|- Two files of one name have no flag ([[same-name]]).
Z|- Two directories of one name are not `Duplicate`; a directory and a file of one name are ([[duplicate-dirs]], [[duplicate-dir-file]], [[dup-root]]).
Z|- `a` and `A` are not `Duplicate` ([[duplicate-near]]).
- A directory `/` is `Absolute` and not `Empty` ([[root-dir-absolute]]). `LPT0` is no device name ([[lpt0]]). A link with a `null` target is `Empty` ([[null-target]]).
T|- A hard link with the name of an earlier symbolic link is `ThroughLink` ([[hard-over-link]]).
"""

_NOTES = """
- **Which flags to refuse.** `Empty`, `Absolute`, `Parent`, `Nul`, `LinkLeaves` and `ThroughLink` matter on every system. `Backslash`, `Drive`, `DeviceName` and `WindowsName` matter only on Windows: elsewhere such bytes are ordinary parts of a name. The guarantee of `check_names` asks for no `Backslash` and no `Drive` on every system.
- **What the guarantee needs.** Entries are created in archive order, in an empty directory. An extractor that creates them in another order, or that moves or renames what it created, is not covered. Neither is a process that changes the directory during the extraction.
- **Other equal names.** `ThroughLink` ignores ASCII case only. A file system that folds other letters, normalises Unicode or skips some code points can treat two different names as one; for it the guarantee asks more.
- **Not covered: short names.** NTFS and FAT can give a file a second, short name. It can be ASCII, and neither `ThroughLink` nor the conditions of the guarantee see it.
T|- **Symbolic link targets on Windows.** `DeviceName` and `WindowsName` judge names and hard link targets, not `Symlink` targets. A caller has to look in those itself for a component that ends with `.` or a space, as the guarantee says.
Z|- **Link targets on Windows.** `DeviceName` and `WindowsName` judge names, not link targets. A caller has to look itself for a target component that ends with `.` or a space, as the guarantee says. A device name in a target is not covered.
Z|- **Not covered: equal names without a link.** `Duplicate` compares bytes. It does not report `a` and `A`, which one file on some systems holds. The guarantee does not depend on `Duplicate`.
- **One pass.** Keep the names of the earlier symbolic links, lower-cased over ASCII, in a tree with one node for each component. Walk the tree once along the components of an entry's name, and see whether the walk meets a link. The work is linear in the total length of the names.
T|  A hard link target is walked in the same way.
  Do not build or hash every prefix of a name: that is quadratic in its length.
"""

_CHOICES = """
T|  - Flags, not errors, and every flag of an entry is reported. The tar formats say nothing on `..` or on links that lead outside, and callers on different systems refuse different sets. Vectors: [[order-name]], [[order-all]].
Z|  - Flags, not errors, and every flag of an entry is reported. APPNOTE forbids some names (4.4.17.1) but says nothing on `..` or links, and callers on different systems refuse different sets. Vectors: [[order-name]], [[order-all]].
T|  - Only `/` separates components, and empty and `.` components are dropped. The tar formats name `/` as the separator; a backslash is reported instead of being read as one. Vectors: [[dot-and-slashes]], [[backslash-parent]].
Z|  - Only `/` separates components, and empty and `.` components are dropped. APPNOTE names `/` as the separator (4.4.17.1); a backslash is reported instead of being read as one. Vectors: [[dot-and-slashes]], [[backslash-parent]].
  - `./` as a directory is sound, because common writers make it. Any other entry without a component is `Empty`. Vectors: [[root-dir]], [[root-file]].
  - `Parent` is reported for every `..` component, also in `a/../b`, which a purely textual clean-up reduces to `b`. After a link, `..` does not lead back. Go's `filepath.IsLocal` accepts such a name. Vector: [[parent]].
  - `DeviceName` is wide: any extension, a colon or spaces after the name, and the superscript digits. Windows versions differ, and the wide rule cannot be read two ways. Vectors: [[device-suffix]], [[device-superscript]], [[device-colon-space]].
T|  - `DeviceName` and `WindowsName` also judge a hard link target: Windows would alter it, and it could then name a symbolic link. Vectors: [[hard-windows]], [[hard-device]].
  - A symbolic link may climb with `..` only at the start of its target, and at most to the root. A target such as `b/..` is flagged even where no link is involved. Python's `tarfile` data filter resolves the path instead. Vectors: [[link-to-root]], [[link-up-after-down]].
T|  - A hard link target may hold no `..`, and a hard link to a symbolic link is `ThroughLink`, because the same target text then sits at another depth. Vectors: [[hard-parent]], [[hard-to-link]].
  - `ThroughLink` ignores ASCII case and folds nothing else, so it needs no Unicode tables. On a file system that compares bytes it can flag a harmless entry; where more is folded, the guarantee asks more. Vectors: [[case]], [[case-not-ascii]], [[fold-range]].
  - A name stays a link for the rest of the archive, and a symbolic link may replace a symbolic link. An extractor may or may not replace what is there; this rule does not depend on it. Vectors: [[link-after-link]], [[still-a-link]].
  - A symbolic link with no component in its name is a prefix of every name. Vectors: [[root-link]], [[link-root-dir]].
Z|  - `Duplicate` compares components byte for byte, and two directories are not duplicates, because writers may state a directory twice. Tools differ in what they do with two equal names. Vectors: [[duplicate-spelling]], [[duplicate-dirs]], [[duplicate-near]].
"""


def _vector_block(fmt):
    lines = [
        "### check_names",
        "",
        "`entries` is the list of NameEntry objects, and the result is one list of flag names for each entry.",
        "",
        "```test-vectors",
    ]
    for vector in vectors(fmt):
        line = json.dumps(vector)
        assert len(line) <= 10000 and line.isascii()
        lines.append(line)
    lines.append("```")
    return "\n".join(lines) + "\n"


def sections(fmt):
    """The markdown of the check_names parts of one spec, keyed by section."""
    assert fmt in _FORMATS
    return {
        "types": _render(_TYPES, fmt),
        "function": _render(_FUNCTION, fmt),
        "contracts": _render(_CONTRACTS, fmt),
        "edge_cases": _render(_EDGE, fmt),
        "notes": _render(_NOTES, fmt),
        "choices": _render(_CHOICES, fmt),
        "test_vectors": _vector_block(fmt),
    }
