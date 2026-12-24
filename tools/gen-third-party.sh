#!/usr/bin/env bash
# tools/gen-third-party.sh — writes THIRD-PARTY.md, the statement of what in this repository
# is not ours (gap 17, block B3; plan gap-closure-7-ownership-and-developers, phase 7).
#
#   bash tools/gen-third-party.sh                 write THIRD-PARTY.md
#   bash tools/gen-third-party.sh --check         exit 1 when THIRD-PARTY.md is not what the
#                                                 tree would generate (used by the licence gate)
#   bash tools/gen-third-party.sh --stock-paths   print the path prefixes that are stock files,
#                                                 one per line (used by the licence gate to
#                                                 prove LICENSE names none of them)
#   bash tools/gen-third-party.sh --ours          print every tracked file that is ours (named
#                                                 by LICENSE, or this repository's automation),
#                                                 one per line (the gate's scan list)
#
# ── WHY A SCRIPT ─────────────────────────────────────────────────────────────────────
# Roughly 700 of this repository's 730 files are MetaQuotes' standard library and examples,
# placed here on purpose (the repository is a MetaTrader data-folder overlay). A statement
# of which files those are, typed by hand, is wrong the day a file is added. This one is
# read from `git ls-files` and from the notices inside the files, never typed: the numbers
# and the lists are the tree's, and the gate fails when the file and the tree disagree.
#
# ── WHAT IT READS ────────────────────────────────────────────────────────────────────
# The git INDEX (`git ls-files -s`), never the working tree, so it answers the same on a
# laptop and in CI, and a file you have not `git add`ed does not exist for it. Run
# `git add -N <new file>` before generating after adding one. Content comes from
# `git cat-file`, so nothing here opens a stock file in a text tool: many are UTF-16LE
# and a text tool that rewrites them corrupts them (see CLAUDE.md, Local verification).
# Each file is decoded in memory only: UTF-16 by its byte-order mark, else bytes read as
# Latin-1, which keeps every ASCII needle findable in the five stock files that are
# neither UTF-8 nor UTF-16.
#
# ── THE PARTITION (every tracked file, but the SDK pointer, is in exactly one class) ──
#   ours (named)      under Experts/sample-ea/, Indicators/sample-in/, tools/, or in the root
#                     folder: what LICENSE names. (Record 0003: "and nothing else".)
#   ours (plumbing)   under .github/ or .githooks/: ours, but LICENSE does not name them.
#   .DS_Store         macOS folder metadata, wherever it sits.
#   compiled          any other .ex5.
#   MetaQuotes        any other file whose text, decoded as above, names MetaQuotes
#                     (case-insensitive) anywhere.
#   no notice         every remaining file.
# "GNU GPL" is a subset of "MetaQuotes": a stock file whose text says "GNU General Public
# License" (case-insensitive).
#
# Portability: python3 only, never shell regex (the repo's other gates do the same).
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

python3 -I - "$ROOT" "${1:-}" <<'PY'
import collections
import os
import re
import subprocess
import sys

root, mode = sys.argv[1], sys.argv[2]
os.chdir(root)
if mode not in ("", "--check", "--stock-paths", "--ours"):
    print("usage: tools/gen-third-party.sh [--check | --stock-paths | --ours]", file=sys.stderr)
    sys.exit(2)

OUT = "THIRD-PARTY.md"
NAMED_DIRS = ("Experts/sample-ea/", "Indicators/sample-in/", "tools/")
PLUMBING_DIRS = (".github/", ".githooks/")
SAMPLE_SOURCES = (".mq4", ".mq5", ".mqh")
BASED_ON = re.compile(r"\b(based on|adapted from|derived from|ported from|copied from)\b[^\n]{0,60}MetaQuotes", re.I)
GPL = re.compile(r"GNU General Public License", re.I)
GPL_V2 = re.compile(r"version\s+2\s+of\s+the\s+License,\s+or\s+\(at\s+your\s+option\)\s+any\s+later\s+version", re.I)
METAQUOTES = re.compile(r"metaquotes", re.I)
COPYRIGHT = re.compile(r"copyright", re.I)


def git_entries():
    raw = subprocess.check_output(["git", "ls-files", "-s", "-z"])
    entries = []
    for item in raw.split(b"\0"):
        if not item:
            continue
        meta, path = item.split(b"\t", 1)
        mode_, sha, _stage = meta.decode().split()
        entries.append((mode_, sha, path.decode("utf-8", "surrogateescape")))
    return entries


def blobs(shas):
    """sha -> bytes for every sha, through ONE `git cat-file --batch`."""
    shas = sorted(set(shas))
    if not shas:
        return {}
    proc = subprocess.run(["git", "cat-file", "--batch"], input=("\n".join(shas) + "\n").encode(),
                          stdout=subprocess.PIPE, check=True)
    data, pos, out = proc.stdout, 0, {}
    for sha in shas:
        eol = data.index(b"\n", pos)
        head = data[pos:eol].decode().split()
        assert len(head) == 3 and head[1] == "blob", (sha, head)
        size = int(head[2])
        out[sha] = data[eol + 1:eol + 1 + size]
        pos = eol + 1 + size + 1
    return out


def decode(raw):
    if raw[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return raw.decode("utf-16", "replace")
    if raw[:3] == b"\xef\xbb\xbf":
        return raw[3:].decode("utf-8", "replace")
    return raw.decode("latin-1")


def klass_by_path(p):
    if os.path.basename(p) == ".DS_Store":
        return "ds"
    if p.startswith(NAMED_DIRS) or "/" not in p:
        return "ours"
    if p.startswith(PLUMBING_DIRS):
        return "plumbing"
    return None  # decided by content


def group(p, k):
    """The row a file belongs to in the by-folder table."""
    parts = p.split("/")
    if len(parts) == 1:
        return "(repository root)"
    if k in ("ours", "plumbing"):
        if p.startswith(("Experts/sample-ea/", "Indicators/sample-in/")):
            return "/".join(parts[:2]) + "/"
        return parts[0] + "/"
    if len(parts) == 2:
        return parts[0] + "/ (files directly in it)"
    return "/".join(parts[:2]) + "/"


entries = git_entries()
gitlinks = [p for m, _s, p in entries if m == "160000"]
files = [(s, p) for m, s, p in entries if m != "160000"]

need = [s for s, p in files if klass_by_path(p) is None and not p.endswith(".ex5")]
need += [s for s, p in files if p.startswith(("Experts/sample-ea/", "Indicators/sample-in/"))
         and p.endswith(SAMPLE_SOURCES)]
data = blobs(need)

klass, text = {}, {}
for sha, p in files:
    k = klass_by_path(p)
    if k is None:
        if p.endswith(".ex5"):
            k = "compiled"
        else:
            text[p] = decode(data[sha])
            k = "metaquotes" if METAQUOTES.search(text[p]) else "none"
    klass[p] = k

gpl_files = sorted(p for p, k in klass.items() if k == "metaquotes" and GPL.search(text[p]))

# ── --ours: the files the gate scans for the retired phrases ───────────────────────────
if mode == "--ours":
    print("\n".join(sorted(p for p, k in klass.items() if k in ("ours", "plumbing"))))
    sys.exit(0)

# ── --stock-paths: what LICENSE must never name ──────────────────────────────────────────
if mode == "--stock-paths":
    prefixes = set()
    for p, k in klass.items():
        if k in ("compiled", "metaquotes", "none"):
            parts = p.split("/")
            prefixes.add("/".join(parts[:2]) if len(parts) >= 3 else p)
    for top in {p.split("/")[0] for p in klass if "/" in p}:
        members = [k for p, k in klass.items() if p.split("/")[0] == top and "/" in p]
        if not any(top == g.split("/")[0] for g in gitlinks) and \
           all(k in ("compiled", "metaquotes", "none", "ds") for k in members):
            prefixes.add(top)
    print("\n".join(sorted(prefixes)))
    sys.exit(0)

# ── counts ───────────────────────────────────────────────────────────────────────────────
total = len(files)
by_class = collections.Counter(klass.values())
rows = collections.OrderedDict()   # group -> Counter


def bump(g, key):
    rows.setdefault(g, collections.Counter())[key] += 1


for p, k in klass.items():
    g = group(p, k)
    bump(g, "files")
    bump(g, k)
    if k == "metaquotes" and p in gpl_files:
        bump(g, "gpl")

ours_ex5 = sorted(p for p, k in klass.items() if k in ("ours", "plumbing") and p.endswith(".ex5"))
stock_ex5 = by_class["compiled"]

# who else is named in the GPL files' own copyright lines
holders = collections.Counter()
for p in gpl_files:
    seen = set()
    for line in text[p].splitlines()[:60]:
        if COPYRIGHT.search(line) and not METAQUOTES.search(line):
            h = re.sub(r"\s+", " ", line.strip(" /*|\r\t+-"))
            if h and h not in seen:
                seen.add(h)
                holders[h] += 1
gpl_v2 = sum(1 for p in gpl_files if GPL_V2.search(text[p]))

none_types = collections.Counter(os.path.splitext(p)[1] or "(no extension)"
                                 for p, k in klass.items() if k == "none")

based_on = []
for sha, p in files:
    if p.startswith(("Experts/sample-ea/", "Indicators/sample-in/")) and p.endswith(SAMPLE_SOURCES):
        for n, line in enumerate(decode(data[sha]).splitlines(), 1):
            if BASED_ON.search(line):
                based_on.append((p, n, line.strip()))
based_on.sort()


def cell(n):
    return str(n) if n else ""


L = []
w = L.append
w("# Third-party files in this repository")
w("")
w("<!-- Generated by `bash tools/gen-third-party.sh` from `git ls-files` and from the notices inside the")
w("files. Do not edit it by hand: change the tree, `git add` any new file, then run the script.")
w("`tools/gate-licence-files.sh` fails when this file differs from what the script writes. -->")
w("")
w("This repository is a MetaTrader data-folder overlay. It holds the files we wrote beside a copy of the")
w("standard library and examples that MetaQuotes ships with MetaTrader, which are not ours. This file says")
w("which is which, folder by folder. It is read from the repository's own file list and from the notices")
w("inside the files.")
w("")
w("## What `LICENSE` covers")
w("")
w("[`LICENSE`](LICENSE) covers only the files we wrote that it names: `Experts/sample-ea/`,")
w("`Indicators/sample-in/`, `tools/` and the files in the repository's root folder. Nothing else here is")
w("licensed by us. The SDK in `Include/themarketrobo/` is a separate repository with its own licence (the")
w("last section).")
w("")
w("| What | Files |")
w("|---|---|")
w("| Ours, named by `LICENSE` | %d |" % by_class["ours"])
w("| Ours, not named by `LICENSE` (`.github/` and `.githooks/`: this repository's own automation) | %d |"
  % by_class["plumbing"])
w("| Text files whose own notice names MetaQuotes | %d |" % by_class["metaquotes"])
w("| Compiled `.ex5` files that are not ours | %d |" % stock_ex5)
w("| Files with no notice | %d |" % by_class["none"])
w("| `.DS_Store` files | %d |" % by_class["ds"])
w("| **Total** | **%d** |" % total)
w("")
w("The SDK pointer (`%s`) is one more entry in the repository and is not counted here." % ", ".join(gitlinks))
w("")
w("## By folder")
w("")
w("| Folder | Files | Ours | Names MetaQuotes | of which GNU GPL | Compiled `.ex5`, not ours | No notice | `.DS_Store` |")
w("|---|---:|---:|---:|---:|---:|---:|---:|")
for g in sorted(rows):
    c = rows[g]
    w("| `%s` | %d | %s | %s | %s | %s | %s | %s |" % (
        g, c["files"], cell(c["ours"] + c["plumbing"]), cell(c["metaquotes"]), cell(c["gpl"]),
        cell(c["compiled"]), cell(c["none"]), cell(c["ds"])))
w("")
w("## MetaQuotes' standard library and examples")
w("")
w("A file whose notice names MetaQuotes is part of the standard library or the examples that MetaQuotes")
w("ships with MetaTrader. Its own notice applies to it, and `LICENSE` grants nothing over it. A folder that")
w("holds some files with no notice is not ours for that reason: nothing outside the folders `LICENSE` names")
w("is licensed by us.")
w("")
w("## Files with a GNU General Public License notice")
w("")
w("%d files carry a GNU General Public License notice; %s read \"version 2 of the License, or (at your"
  % (len(gpl_files), "all of them" if gpl_v2 == len(gpl_files) else "%d of them" % gpl_v2))
w("option) any later version\". Their own notices apply to them, and `LICENSE` grants nothing over them.")
w("")
if holders:
    w("Copyright lines in those notices that do not name MetaQuotes:")
    w("")
    for h, n in sorted(holders.items(), key=lambda kv: (-kv[1], kv[0])):
        w("- `%s` (%d file%s)" % (h, n, "" if n == 1 else "s"))
    w("")
w("The files:")
w("")
for p in gpl_files:
    w("- `%s`" % p)
w("")
w("## Compiled files")
w("")
w("The tree holds %d compiled `.ex5` files that are not ours, counted by folder above, and %d in our own"
  % (stock_ex5, len(ours_ex5)))
w("sample folders (%s)," % ", ".join("`%s`" % p for p in ours_ex5))
w("which are builds of our sample sources. Nothing in this repository's checks rebuilds them.")
w("")
w("## Files with no notice")
w("")
w("%d files carry no notice at all, so this repository states no origin for them. By type: %s."
  % (by_class["none"], ", ".join("`%s` %d" % (e, n) for e, n in sorted(none_types.items(), key=lambda kv: (-kv[1], kv[0])))))
w("")
w("## Our files that say they are based on MetaQuotes' work")
w("")
if based_on:
    w("`LICENSE` covers our changes to these files only:")
    w("")
    for p, n, line in based_on:
        w("- `%s:%d`: `%s`" % (p, n, line))
else:
    w("None of our sample sources says so.")
w("")
w("## The SDK's licence and notices")
w("")
w("`Include/themarketrobo/` is the SDK, a git submodule of its own repository, `TheMarketRobo/sdk-mql5-lib`.")
w("Its licence is `Include/themarketrobo/LICENSE`, and the third-party notice for the file it adapts is")
w("`Include/themarketrobo/THIRD-PARTY-NOTICES.md`. They apply from the SDK's first release that carries them.")
w("")
doc = "\n".join(L) + "\n"

if mode == "--check":
    cur = None
    try:
        with open(OUT, "rb") as fh:
            cur = fh.read()
    except OSError:
        pass
    if cur is None:
        print("gen-third-party: %s is missing; run: bash tools/gen-third-party.sh" % OUT)
        sys.exit(1)
    if cur != doc.encode("utf-8"):
        print("gen-third-party: %s differs from what the tree generates (a file was added, removed or "
              "changed its notice); run: bash tools/gen-third-party.sh, then git add %s" % (OUT, OUT))
        sys.exit(1)
    print("gen-third-party: %s matches the tree (%d files)." % (OUT, total))
    sys.exit(0)

with open(OUT, "wb") as fh:
    fh.write(doc.encode("utf-8"))
print("gen-third-party: wrote %s (%d files: %d ours, %d name MetaQuotes, %d compiled, %d no notice, %d .DS_Store)."
      % (OUT, total, by_class["ours"] + by_class["plumbing"], by_class["metaquotes"], stock_ex5,
         by_class["none"], by_class["ds"]))
PY
