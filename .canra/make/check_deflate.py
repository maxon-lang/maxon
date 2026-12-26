#!/usr/bin/python3.12
"""Checks specs/canra/deflate/deflate.spec.md: the site's rules for spec files, and every test vector
against deflate_ref.py. Exits with 1 when something is wrong."""
import hashlib
import json
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import deflate_ref  # noqa: E402
import make_deflate  # noqa: E402

ASSERTION = re.compile(r"length\(result\.content\) == (\d+) and hex\(sha256\(result\.content\)\) == '([0-9a-f]{64})'"
                       r"(?: and result\.used == (\d+))?")
PROBLEMS = []


def wrong(text):
    PROBLEMS.append(text)


def unhex(value):
    if value != value.lower() or not re.fullmatch(r"([0-9a-f]{2})*", value):
        raise ValueError("not lower-case hex")
    return bytes.fromhex(value)


def data_of(v):
    """The bytes argument of a vector, from `data_hex` or from the `[hex, times]` of `data_runs`."""
    args = v["input"]["args"]
    if "data_hex" in args:
        return unhex(args["data_hex"])
    return b"".join(unhex(part) * times for part, times in args["data_runs"])


def holds(expected, content, used):
    """Whether a result satisfies what a vector expects."""
    if "assertion" not in expected:
        more = {} if used is None else {"used": used}
        return expected == {"result": dict(content_hex=content.hex(), **more)} and len(content) <= make_deflate.HEX_ANSWER
    m = ASSERTION.fullmatch(expected["assertion"])
    return bool(m) and int(m[1]) == len(content) and m[2] == hashlib.sha256(content).hexdigest() \
        and (m[3] is None if used is None else m[3] == str(used))


def check_answer(v):
    i, args, expected = v["id"], v["input"]["args"], v["expected"]
    data = data_of(v)
    try:
        if v["function"] == "inflate":
            content, used = deflate_ref.inflate(data, args["limit"])
            results = [(content, used)]
        else:
            results = [(deflate_ref.round_trip(data, w), None) for w in deflate_ref.WRITERS]
            if any(content != data for content, _ in results):
                wrong("%s: a writer's stream does not give the data back" % i)
    except deflate_ref.InflateError as e:
        if expected != {"error": str(e)}:
            wrong("%s: expected %s, the reference gives %s" % (i, json.dumps(expected)[:300], e))
        return None
    for content, used in results:
        if not holds(expected, content, used):
            wrong("%s: expected %s, the reference gives %d bytes %s, used %s" % (
                i, json.dumps(expected)[:300], len(content), content[:40].hex(), used))
    return len(results[0][0])


def check_file(raw):
    if any(b > 0x7E or b < 0x20 and b not in (9, 10) for b in raw):
        wrong("a byte that is not printable ASCII")
    text = raw.decode("ascii", "replace")
    _, front, body = text.split("+++\n", 2)
    meta = tomllib.loads(front)
    if meta["name"] != "deflate" or meta["version"] != "1" or "status" in meta or "difficulty" in meta:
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
        if re.search(r"(?i)maxon|claude|\.canra|_ref\.py|make_", line):
            wrong("line %d: names the workshop" % n)
    if fence is not None:
        wrong("an open fence")
    if cells > 2000:
        wrong("%d table cells" % cells)
    h2 = re.findall(r"(?m)^## (.*)$", body)
    order = ["Overview", "Types", "Functions", "Behavioral Contracts", "Edge Cases", "Implementation Notes", "References", "Test Vectors"]
    if h2 != order:
        wrong("H2 order %s" % h2)
    for name in meta["api"]["functions"]:
        if "\n### %s\n" % name not in body:
            wrong("no section for %s" % name)
    defined = set(re.findall(r"(?m)^type (\w+) =", body))
    if defined != set(meta["api"]["types"]):
        wrong("types: %s" % (defined ^ set(meta["api"]["types"])))
    return meta, body, vectors, cells


def main():
    with open(make_deflate.SPEC, "rb") as f:
        raw = f.read()
    if raw != make_deflate.text().encode("ascii"):
        wrong("the file is not what make_deflate.py writes")
    meta, body, vectors, cells = check_file(raw)
    seen, errors, counts, runs, inputs = set(), {}, {}, {}, {}
    prefixes = {"inflate": "inflate-", "round_trip": "round-trip-"}
    for v in vectors:
        i = v["id"]
        if set(v) != {"id", "function", "input", "expected", "tags"} or set(v["input"]) != {"args"} or len(v["expected"]) != 1:
            wrong("%s: keys" % i)
        if i in seen or not re.fullmatch(r"[a-z0-9][a-z0-9-]*", i):
            wrong("%s: id" % i)
        seen.add(i)
        if not all(re.fullmatch(r"[a-z0-9][a-z0-9-]*", t) for t in v["tags"]) or len(set(v["tags"])) != len(v["tags"]):
            wrong("%s: tags" % i)
        function = v["function"]
        if function not in meta["api"]["functions"]:
            wrong("%s: function" % i)
        if not i.startswith(prefixes[function]) or ("error" in v["expected"]) != i.startswith("inflate-err-"):
            wrong("%s: prefix" % i)
        counts[function] = counts.get(function, 0) + 1
        args = dict(v["input"]["args"])
        if "data_runs" in args:
            runs.setdefault(function, []).append(i)
            del args["data_runs"]
        else:
            del args["data_hex"]
        if list(args) != (["limit"] if function == "inflate" else []):
            wrong("%s: arguments" % i)
        if "error" in v["expected"]:
            errors[v["expected"]["error"]] = errors.get(v["expected"]["error"], 0) + 1
        size = check_answer(v)
        if size is not None and size > 70000:
            wrong("%s: %d bytes of content" % (i, size))
        key = function + json.dumps(v["input"])
        if key in inputs:
            wrong("%s has the input of %s" % (i, inputs[key]))
        inputs[key] = i
    if {f: len(x) for f, x in runs.items()} != {"inflate": 1, "round_trip": 1}:
        wrong("data_runs stands in %s" % runs)
    block = re.search(r"(?ms)^type InflateError =\n(.*?)^```", body).group(1)
    variants = set(re.findall(r"\| (\w+)", block))
    if variants != set(errors):
        wrong("InflateError: variants %s" % (variants ^ set(errors)))
    prose = body[:body.index("## Test Vectors")]
    named = set(re.findall(r"`((?:inflate|round-trip)-[a-z0-9-]+)`", prose))
    for i in sorted(named - seen):
        wrong("the text names %s, which is no vector" % i)
    print("%d bytes, %d table cells, %d vectors: %s" % (len(raw), cells, len(vectors), counts))
    print("errors:", errors)
    print("not named in the text:", " ".join(sorted(i for i in seen - named)))
    for p in PROBLEMS:
        print("WRONG", p)
    sys.exit(bool(PROBLEMS))


if __name__ == "__main__":
    main()
