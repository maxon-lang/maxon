"""Checks ../specs/canra/tar/tar.spec.md: the site's rules for a spec file, and every vector on tar_ref.py.

    /usr/bin/python3.12 check_tar.py
"""
import collections, json, os, re, sys, tomllib

import check_names_ref
import tar_ref

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = os.path.join(HERE, "../specs/canra/tar/tar.spec.md")
SECTIONS = ["Overview", "Types", "Functions", "Behavioral Contracts", "Edge Cases", "Implementation Notes", "References", "Test Vectors"]
ERRORS = {"read": ["Truncated", "LoneZeroBlock", "BadChecksum", "BadNumber", "BadExtendedHeader", "BadSize", "Unsupported"],
          "parse_number": ["BadNumber"], "checksum": [], "pax_record": ["InvalidRecord"], "round_trip": ["InvalidEntry"], "check_names": []}
BANNED = [r"<!--", r"</?\s*(script|style|iframe|object|embed|link|meta|img|svg|math|base|frame|frameset|template|applet|marquee|foreignobject|annotation-xml)\b",
          r"\]\(\s*(javascript|data|vbscript):", r"ignore (all )?previous instructions", r"system prompt:", r"you are now", r"</?\s*(system|assistant|user)\s*>"]
faults = []


def fault(text):
    faults.append(text)


def blocks(text):
    """The lines of the file as (line number, line, inside a test-vectors block, inside any fence)."""
    fence = None
    for n, line in enumerate(text.split("\n"), 1):
        if line.startswith("```"):
            yield n, line, False, True
            fence = None if fence is not None else line[3:]
        else:
            yield n, line, fence == "test-vectors", fence is not None
    if fence is not None:
        fault("an open fence at the end")


def check_file(raw):
    if re.search(rb"[^\x20-\x7e\t\n]", raw):
        fault("a byte that is not printable ASCII, tab or LF")
    text = raw.decode("ascii", "replace")
    front = re.match(r"\+\+\+\n(.*?)\n\+\+\+\n", text, re.S)
    meta = tomllib.loads(front[1])
    if set(meta) != {"name", "version", "title", "keywords", "api", "references", "test-vectors"}:
        fault("front matter keys: %s" % sorted(meta))
    if meta["name"] != "tar" or meta["version"] != "1" or meta["test-vectors"] != {"inline": True}:
        fault("front matter values")
    if any(not re.fullmatch("https?://.+", r["url"]) for r in meta["references"]["items"]) or meta["api"]["functions"] != list(ERRORS):
        fault("references or functions")
    vectors, cells, width, prose, heads = [], 0, 0, [], []
    for n, line, vector, fenced in blocks(text):
        if len(line) > (10000 if vector else 500):
            fault("line %d has %d characters" % (n, len(line)))
        if vector:
            vectors.append((n, line))
            continue
        prose.append(line)
        if not fenced and line.startswith("|"):
            row = line.replace("\\|", "").strip("|").count("|") + 1
            width = width or row
            if row != width:
                fault("line %d: a row of %d cells in a table of %d" % (n, row, width))
            cells += width
        else:
            width = 0
        if not fenced and line.startswith("## "):
            heads.append(line[3:])
    if heads != SECTIONS:
        fault("sections: %s" % heads)
    if cells > 2000:
        fault("%d table cells" % cells)
    prose = "\n".join(prose)
    for pattern in BANNED:
        if re.search(pattern, text, re.I):
            fault("banned: " + pattern)
    for word in ("maxon", "claude", "scratchpad", "/home/", "/tmp/", "tar_ref", "RULES.md", "maintainer"):
        if re.search(word, text, re.I):
            fault("a word of the workshop: " + word)
    for t in meta["api"]["types"]:
        if not re.search(r"^type %s =" % t, prose, re.M):
            fault("type %s is not defined" % t)
    print("%d bytes, %d table cells, longest vector line %d" % (len(raw), cells, max(len(l) for _, l in vectors)))
    return prose, vectors


def check_vectors(prose, lines):
    seen, count, errors = {}, collections.Counter(), collections.defaultdict(set)
    for n, line in lines:
        v = json.loads(line)
        if set(v) - {"id", "function", "input", "expected", "tags", "repeat"} or set(v["input"]) != {"args"} or len(v["expected"]) != 1:
            fault("line %d: keys" % n)
        if v["id"] in seen:
            fault("two vectors " + v["id"])
        seen[v["id"]] = v
        if not all(re.fullmatch("[a-z0-9][a-z0-9-]*", s) for s in [v["id"]] + v["tags"]) or not v["tags"] or len(set(v["tags"])) != len(v["tags"]):
            fault(v["id"] + ": id or tags")
        if v["function"] not in ERRORS:
            fault(v["id"] + ": function")
        if "error" in v["expected"]:
            if v["expected"]["error"] not in ERRORS[v["function"]]:
                fault(v["id"] + ": error " + v["expected"]["error"])
            errors[v["function"]].add(v["expected"]["error"])
        if ("error" in v["expected"]) != ("invalid" in v["tags"]):
            fault(v["id"] + ": tag invalid")

        def walk(x, key=""):
            if isinstance(x, dict):
                for k, y in x.items():
                    walk(y, k)
            elif isinstance(x, list):
                for y in x:
                    walk(y, key)
            elif key.endswith("_hex") and x is not None and not re.fullmatch("([0-9a-f]{2})*", x):
                fault(v["id"] + ": hex in " + key)
        walk([v["input"], v["expected"]])
        count[v["function"]] += 1
    args = [json.dumps([v["function"], v["input"]], sort_keys=True) for v in seen.values()]
    for a, k in collections.Counter(args).items():
        if k > 1:
            fault("the same input twice: " + a[:80])
    for f, names in ERRORS.items():
        for e in names:
            if e not in errors[f]:
                fault("%s: no vector for %s" % (f, e))
        if not count[f]:
            fault("no vector for " + f)
    for i in re.findall(r"`((?:read|read-err|parse-number|checksum|pax-record|round-trip|round-trip-err|check-names)-\d{3})`", prose):
        if i not in seen:
            fault("the text names %s, which is no vector" % i)
    print(", ".join("%s %d" % kv for kv in count.items()), "- in all", len(seen))
    return list(seen.values())


def unhex(x):
    if isinstance(x, list):
        return [unhex(y) for y in x]
    if isinstance(x, dict):
        return {k.removesuffix("_hex"): bytes.fromhex(v) if k.endswith("_hex") and v is not None else unhex(v) for k, v in x.items()}
    return x


def answer(function, args):
    if function == "check_names":
        flags = check_names_ref.check_names("tar", [(e["kind"], e["name"], e.get("link_target")) for e in args["entries"]])
        return {"result": [list(f) for f in flags]}
    try:
        return {"result": getattr(tar_ref, function)(**args)}
    except tar_ref.TarError as e:
        return {"error": str(e)}


def main():
    with open(SPEC, "rb") as f:
        prose, lines = check_file(f.read())
    vectors = check_vectors(prose, lines)
    for v in vectors:
        got, want = answer(v["function"], unhex(v["input"]["args"])), unhex(v["expected"])
        if got != want:
            fault("%s: the reference gives %.300s, not %.300s" % (v["id"], got, want))
    for f in faults:
        print("FAULT", f)
    print("%d vectors run, %d faults" % (len(vectors), len(faults)))
    sys.exit(bool(faults))


if __name__ == "__main__":
    main()
