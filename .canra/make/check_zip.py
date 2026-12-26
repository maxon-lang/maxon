#!/usr/bin/python3.12
"""Checks specs/canra/zip/zip.spec.md: the site's rules for spec files, and every test vector
against zip_ref.py and check_names_ref.py. Exits with 1 when something is wrong."""
import json
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import check_names_ref  # noqa: E402
import make_zip  # noqa: E402
import zip_ref  # noqa: E402

PROBLEMS = []


def wrong(text):
    PROBLEMS.append(text)


def unhex(value):
    if value != value.lower() or not re.fullmatch(r"([0-9a-f]{2})*", value):
        raise ValueError("not lower-case hex")
    return bytes.fromhex(value)


def answer(v):
    args, function = v["input"]["args"], v["function"]
    try:
        if function == "read":
            return {"result": zip_ref.read(unhex(args["archive_hex"]))}
        if function == "crc32":
            return {"result": zip_ref.crc32(unhex(args["data_hex"]))}
        if function == "dos_time":
            return {"result": zip_ref.dos_time(args["date"], args["time"])}
        if function == "round_trip":
            one = zip_ref.round_trip(args["entries"], unhex(args["comment_hex"]))
            two = zip_ref.round_trip(args["entries"], unhex(args["comment_hex"]), stream=True)
            if one != two:
                wrong("%s: the two writers differ" % v["id"])
            return {"result": one}
        if function == "check_names":
            entries = [(e["kind"], unhex(e["name_hex"]), unhex(e["link_target_hex"]) if "link_target_hex" in e else None)
                       for e in args["entries"]]
            return {"result": check_names_ref.check_names("zip", entries)}
    except zip_ref.ZipError as e:
        return {"error": str(e)}
    raise ValueError("no such function")


def walk_hex(value, key=""):
    if isinstance(value, dict):
        for k, x in value.items():
            walk_hex(x, k)
    elif isinstance(value, list):
        for x in value:
            walk_hex(x, key)
    elif key.endswith("_hex") and value is not None:
        unhex(value)


def check_file(raw):
    if any(b > 0x7E or b < 0x20 and b not in (9, 10) for b in raw):
        wrong("a byte that is not printable ASCII")
    text = raw.decode("ascii", "replace")
    _, front, body = text.split("+++\n", 2)
    meta = tomllib.loads(front)
    if meta["name"] != "zip" or meta["version"] != "1" or "status" in meta or "difficulty" in meta:
        wrong("front matter")
    lines = text.split("\n")
    vectors, fence, cells, width = [], None, 0, 0
    for n, line in enumerate(lines, 1):
        if line.startswith("```"):
            fence = None if fence is not None else line[3:]
            if fence == "":
                wrong("line %d: a fence without a language" % n)
            continue
        if len(line) > (10000 if fence == "test-vectors" else 500):
            wrong("line %d has %d characters" % (n, len(line)))
        if fence == "test-vectors":
            vectors.append(json.loads(line))
            if json.dumps(vectors[-1]) != line:
                wrong("line %d: a repeated key or another spacing" % n)
            continue
        if line != line.rstrip():
            wrong("line %d ends with a blank" % n)
        if fence is None and line.startswith("|"):
            width = width or len(line.strip("|").split("|"))
            cells += width
            if len(line.strip()[1:-1].split("|")) != width:
                wrong("line %d: a table row of another width" % n)
        else:
            width = 0
        prose = re.sub(r"`[^`]*`", "", line) if fence is None else ""
        if re.search(r"<[A-Za-z/!]", prose):
            wrong("line %d: raw HTML" % n)
        if re.search(r"(?i)javascript:|data:[a-z]|vbscript:|previous instructions|system prompt|you are now|<!--", line):
            wrong("line %d: a banned pattern" % n)
        if re.search(r"(?i)maxon|claude|names\.py|\.canra", line):
            wrong("line %d: names the workshop" % n)
    if fence is not None:
        wrong("an open fence")
    if cells > 2000:
        wrong("%d table cells" % cells)
    h2 = re.findall(r"(?m)^## (.*)$", body)
    order = ["Overview", "Types", "Functions", "Behavioral Contracts", "Edge Cases", "Implementation Notes", "References", "Test Vectors"]
    if h2 != order:
        wrong("H2 order %s" % h2)
    functions = meta["api"]["functions"]
    for name in functions:
        if "\n### %s\n" % name not in body:
            wrong("no section for %s" % name)
    defined = set(re.findall(r"(?m)^type (\w+) =", body))
    if defined != set(meta["api"]["types"]):
        wrong("types: %s" % (defined ^ set(meta["api"]["types"])))
    return meta, body, vectors, cells


def main():
    with open(make_zip.SPEC, "rb") as f:
        raw = f.read()
    if raw != make_zip.text().encode("ascii"):
        wrong("the file is not what make_zip.py writes")
    meta, body, vectors, cells = check_file(raw)
    seen, errors, counts = set(), {}, {}
    for v in vectors:
        i = v["id"]
        if set(v) - {"id", "function", "input", "expected", "tags", "repeat"} or set(v["input"]) != {"args"} or len(v["expected"]) != 1:
            wrong("%s: keys" % i)
        if i in seen or not re.fullmatch(r"[a-z0-9][a-z0-9-]*", i):
            wrong("%s: id" % i)
        seen.add(i)
        if not all(re.fullmatch(r"[a-z0-9][a-z0-9-]*", t) for t in v["tags"]) or len(set(v["tags"])) != len(v["tags"]):
            wrong("%s: tags" % i)
        if v["function"] not in meta["api"]["functions"]:
            wrong("%s: function" % i)
        counts[v["function"]] = counts.get(v["function"], 0) + 1
        if "error" in v["expected"]:
            errors.setdefault(v["function"], set()).add(v["expected"]["error"])
        walk_hex(v)
        got = answer(v)
        if got != v["expected"]:
            wrong("%s: expected %s, the reference gives %s" % (i, json.dumps(v["expected"])[:300], json.dumps(got)[:300]))
    inputs = {}
    for v in vectors:
        key = v["function"] + json.dumps(v["input"])
        if key in inputs:
            wrong("%s has the input of %s" % (v["id"], inputs[key]))
        inputs[key] = v["id"]
    for function, name in (("read", "ZipError"), ("dos_time", "DosTimeError"), ("round_trip", "NewEntryError")):
        block = re.search(r"(?ms)^type %s =\n(.*?)^```" % name, body).group(1)
        variants = set(re.findall(r"\| (\w+)", block))
        if variants != errors.get(function, set()):
            wrong("%s: variants %s" % (function, variants ^ errors.get(function, set())))
    prose = body[:body.index("## Test Vectors")]
    named = set(re.findall(r"`((?:read|crc32|dos-time|round-trip|check-names)-[a-z0-9-]+)`", prose))
    for i in sorted(named - seen):
        wrong("the text names %s, which is no vector" % i)
    print("%d bytes, %d table cells, %d vectors: %s" % (len(raw), cells, len(vectors), counts))
    print("not named in the text:", " ".join(sorted(i for i in seen - named if not i.startswith("check-names"))))
    for p in PROBLEMS:
        print("WRONG", p)
    sys.exit(bool(PROBLEMS))


if __name__ == "__main__":
    main()
