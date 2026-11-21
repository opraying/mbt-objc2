#!/usr/bin/env python3
"""Build Objc2Tools/doc-links.tsv: Objective-C symbol -> developer.apple.com path.

Reads Apple's public documentation navigator index (symbol names and page
paths only, no documentation text) for every framework package in the repo:
  https://developer.apple.com/tutorials/data/index/<framework>

Keys match the translator's doc keys (Objc2Tools/doc.mbt):
  class:NSWindow                    (classes, protocols, structs, enums, typedefs)
  method:NSWindow -makeKeyAndOrderFront:   (+ for class methods)
  prop:NSWindow title               (properties; getter / isX / setX: look it up)
  fn:CGColorCreate / const:NSApp     (functions / variables, enum cases, macros)
Value: the path after /documentation/ (e.g. appkit/nswindow).

Usage: python3 scripts/fetch-doc-links.py [-j 16]
"""
import concurrent.futures
import json
import os
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Objc2Tools", "doc-links.tsv")  # gitignored cache
BASE = "https://developer.apple.com/tutorials/data/index/"
SKIP = {"Objc2Runtime", "Objc2Encode", "Objc2Tools", "generated", "examples", "scripts", "_build"}
TYPE_KINDS = {"class", "protocol", "struct", "enum", "typealias", "union"}
GLOBAL_KINDS = {"func": "fn", "var": "const", "case": "const", "macro": "const", "let": "const"}


# Indexes without a package of their own: NSObject (class + protocol) lives
# in the Objective-C runtime docs; every class inherits from it.
EXTRA = ["ObjectiveC"]


def packages():
    yield from EXTRA
    for name in sorted(os.listdir(ROOT)):
        if name in SKIP or name.startswith("."):
            continue
        if os.path.isfile(os.path.join(ROOT, name, "moon.pkg")):
            yield name


def fetch(fw):
    url = BASE + fw.lower()
    req = urllib.request.Request(url, headers={"User-Agent": "objc2-doc-links"})
    err = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return fw, json.load(r)
        except urllib.error.HTTPError as e:
            if e.code == 404:  # no index for this framework
                return fw, e
            err = e
        except Exception as e:
            err = e
        time.sleep(1 + attempt)
    return fw, err


def entries(index):
    occ = index.get("interfaceLanguages", {}).get("occ", [])
    nodes = []

    def walk(n):
        for c in n.get("children", []) or []:
            if c.get("path") and not c.get("external"):
                nodes.append(c)
            walk(c)

    for top in occ:
        walk(top)
    path_title = {}
    for n in nodes:
        if n.get("type") in TYPE_KINDS:
            path_title.setdefault(n["path"], n["title"])
    out = {}

    def put(k, p):
        out.setdefault(k, p[len("/documentation/"):])

    for n in nodes:
        t, title, path = n.get("type"), n.get("title", ""), n["path"]
        if not path.startswith("/documentation/"):
            continue
        if t in TYPE_KINDS:
            put("class:" + title, path)
        elif t in GLOBAL_KINDS:
            put(GLOBAL_KINDS[t] + ":" + title, path)
        elif t in ("method", "property", "init", "subscript"):
            owner = path_title.get(path.rsplit("/", 1)[0])
            if owner is None:
                continue
            if t in ("method", "init") and title[:2] in ("- ", "+ "):
                put("method:%s %s%s" % (owner, title[0], title[2:]), path)
            elif t == "property" and title and title[0].isalpha():
                # The translator maps getters / isX / setX: back to this.
                put("prop:%s %s" % (owner, title), path)
    return out


def main():
    jobs = 16
    if "-j" in sys.argv:
        jobs = int(sys.argv[sys.argv.index("-j") + 1])
    merged = {}
    missing = []
    with concurrent.futures.ThreadPoolExecutor(jobs) as ex:
        for fw, data in ex.map(fetch, packages()):
            if isinstance(data, Exception):
                missing.append(fw)
                continue
            for k, p in entries(data).items():
                merged.setdefault(k, p)
    with open(OUT, "w") as f:
        f.write("# key\tpath under https://developer.apple.com/documentation/ (scripts/fetch-doc-links.py)\n")
        for k in sorted(merged):
            f.write("%s\t%s\n" % (k, merged[k]))
    print("wrote %d links to %s; no index: %s" % (len(merged), OUT, " ".join(missing) or "-"))


if __name__ == "__main__":
    main()