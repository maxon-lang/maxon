#!/usr/bin/python3.12
"""Checks specs/canra/gzip/gzip.spec.md: the site's rules for spec files, and every test vector
against gzip_ref.py. Exits with 1 when something is wrong."""
import json
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gzip_ref  # noqa: E402
import make_gzip  # noqa: E402

PROBLEMS = []
PREFIX = {"read": ("read-", "read-err-"), "crc32": ("crc32-",), "round_trip": ("round-trip-",)}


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
            assert list(args) == ["data_hex", "limit"], v["id"]
            limit = args["limit"]
            assert limit is None or type(limit) is int and limit >= 0, v["id"]
            return {"result": {"members": gzip_ref.read(unhex(args["data_hex"]), limit)}}
        if function == "crc32":
            assert list(args) == ["data_hex"], v["id"]
            return {"result": gzip_ref.crc32(unhex(args["data_hex"]))}
        if function == "round_trip":
            assert list(args) == ["data_hex"], v["id"]
            return {"result": gzip_ref.round_trip(unhex(args["data_hex"]))}
    except gzip_ref.GzipError as e:
        return {"error": str(e)}
    raise ValueError("no such function")


def walk_hex(value, key=""):
    if isinstance(value, dict):
        for k, x in value.items():
            if k.endswith("_runs"):
                wrong("a %s field" % k)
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
    if meta["name"] != "gzip" or meta["version"] != "1" or "status" in meta or "difficulty" in meta:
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
    with open(make_gzip.SPEC, "rb") as f:
        raw = f.read()
    if raw != make_gzip.text().encode("ascii"):
        wrong("the file is not what make_gzip.py writes")
    meta, body, vectors, cells = check_file(raw)
    seen, errors, counts = set(), {}, {}
    for v in vectors:
        i = v["id"]
        if set(v) - {"id", "function", "input", "expected", "tags"} or set(v["input"]) != {"args"} or len(v["expected"]) != 1:
            wrong("%s: keys" % i)
        if i in seen or not re.fullmatch(r"[a-z0-9][a-z0-9-]*", i):
            wrong("%s: id" % i)
        seen.add(i)
        if not all(re.fullmatch(r"[a-z0-9][a-z0-9-]*", t) for t in v["tags"]) or len(set(v["tags"])) != len(v["tags"]):
            wrong("%s: tags" % i)
        if v["function"] not in meta["api"]["functions"]:
            wrong("%s: function" % i)
        if not i.startswith(PREFIX[v["function"]]) or i.startswith("read-err-") != ("error" in v["expected"]):
            wrong("%s: prefix" % i)
        counts[v["function"]] = counts.get(v["function"], 0) + 1
        if "error" in v["expected"]:
            errors.setdefault(v["function"], []).append(v["expected"]["error"])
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
    block = re.search(r"(?ms)^type GzipError =\n(.*?)^```", body).group(1)
    variants = set(re.findall(r"\| (\w+)", block))
    if variants != set(errors.get("read", [])):
        wrong("GzipError: variants %s" % (variants ^ set(errors.get("read", []))))
    prose = body[:body.index("## Test Vectors")]
    named = set(re.findall(r"`((?:read|crc32|round-trip)-[a-z0-9-]+)`", prose))
    for i in sorted(named - seen):
        wrong("the text names %s, which is no vector" % i)
    print("%d bytes, %d table cells, %d vectors: %s" % (len(raw), cells, len(vectors), counts))
    print("read errors:", {e: errors["read"].count(e) for e in dict.fromkeys(errors["read"])})
    print("longest vector line:", max(len(x) for x in raw.split(b"\n") if x.startswith(b"{")))
    print("not named in the text:", " ".join(sorted(seen - named)))
    for p in PROBLEMS:
        print("WRONG", p)
    sys.exit(bool(PROBLEMS))


if __name__ == "__main__":
    main()
