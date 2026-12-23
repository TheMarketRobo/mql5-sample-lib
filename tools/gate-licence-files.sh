#!/usr/bin/env bash
# tools/gate-licence-files.sh — the sample library carries a licence that names only our own
# folders, and a generated statement of everything else (gap 17, block B3; plan
# gap-closure-7-ownership-and-developers).
#
# ONE implementation, called by BOTH .github/workflows/ci.yml (a second step of the job
# `secret-defaults`, so no new required context exists — the same shape as the SDK's gate of
# the same name) and tools/verify-local.sh.
#
# ── WHAT IT DEFENDS ──────────────────────────────────────────────────────────────────
# This repository is PUBLIC, and about 700 of its 730 files are MetaQuotes' standard library
# and examples (the repository is a MetaTrader data-folder overlay; they are there on
# purpose, decision D-b). A licence file that could be read as covering them would grant
# what is not ours to grant. So: the licence is pinned (a change is a two-file change a
# reviewer sees), it must name our folders and no stock path, and a generated statement says
# what the rest is. A published licence cannot be taken back for a released version, so the
# cheap time to catch a wrong file is here, before the merge that publishes it.
#
# It fails (exit 1, every finding printed) when:
#   1. LICENSE is missing, or its SHA-256 differs from tools/licence.sha256 (a re-pin is a
#      decision: the owner signs the texts off, errand E-5, not this script); or it does not
#      open with its copyright line.
#   2. LICENSE does not name each of our three folders, `Experts/sample-ea/`,
#      `Indicators/sample-in/` and `tools/`, or names any stock path (the prefixes
#      `tools/gen-third-party.sh --stock-paths` derives from the tree: every folder that
#      holds MetaQuotes' files, compiled files or files with no notice).
#   3. LICENSE's text from its SPDX line on differs from the SDK's own LICENSE, read from
#      the checked-out submodule. ("The same text as the SDK's.") A checkout without the
#      submodule (the `secret-defaults` CI job takes none) prints a NOTE and does not compare;
#      the pin in rule 1 still holds there, and verify-local.sh compares on every laptop run.
#   4. THIRD-PARTY.md is missing, or is not what `tools/gen-third-party.sh` writes for the
#      tree (a file was added or removed, or a stock file's notice changed).
#   5. One of the four sample sources, or any other .mq4/.mq5/.mqh file under
#      Experts/sample-ea/ or Indicators/sample-in/, lacks `// SPDX-License-Identifier:
#      Apache-2.0 WITH LLVM-exception` or the holder line (LICENSE's first line) in its
#      first 12 lines, or has a `#property copyright` naming anyone else ("one holder across
#      the files under one licence", decision record 0003).
#   6. A file of ours says "All rights reserved" (any case) or names the retired staging host,
#      `staging.themarketrobo.com`. "Ours" is the generator's `--ours` list. A stock file may
#      say "All rights reserved" about its own author, and is never scanned.
#
# The gate's own text, its red-proof script and the generator name the phrases they search
# for, so they are skipped by rule 6.
#
# Portability: parsing is python3, never shell regex (the repo's other gates do the same).
# Encoding: it reads files as bytes and decodes in memory only; it opens no stock UTF-16
# file in a text tool and writes nothing.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

STOCK="$(bash tools/gen-third-party.sh --stock-paths 2>&1)" || { echo "gate-licence-files: FAIL — tools/gen-third-party.sh --stock-paths failed:"; echo "$STOCK"; exit 1; }
OURS="$(bash tools/gen-third-party.sh --ours 2>&1)" || { echo "gate-licence-files: FAIL — tools/gen-third-party.sh --ours failed:"; echo "$OURS"; exit 1; }
GEN_OUT="$(bash tools/gen-third-party.sh --check 2>&1)"
GEN_RC=$?

STOCK="$STOCK" OURS="$OURS" GEN_OUT="$GEN_OUT" GEN_RC="$GEN_RC" python3 -I - "$ROOT" <<'PY'
import hashlib
import os
import re
import subprocess
import sys

os.chdir(sys.argv[1])

SPDX = "// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception"
HEAD_LINES = 12                      # an SPDX line sits directly under the header box
FOLDERS = ("Experts/sample-ea/", "Indicators/sample-in/", "tools/")
SAMPLE_DIRS = ("Experts/sample-ea/", "Indicators/sample-in/")
SAMPLE_SOURCES = (".mq4", ".mq5", ".mqh")
FOUR = ("Experts/sample-ea/SampleTMRBot.mq5", "Experts/sample-ea/SampleTMRBot.mq4",
        "Indicators/sample-in/SampleTMRZigZag.mq5", "Indicators/sample-in/SampleTMRZigZag.mq4")
SDK_LICENSE = "Include/themarketrobo/LICENSE"
SELF = {"tools/gate-licence-files.sh", "tools/test-gate-licence-files.sh", "tools/gen-third-party.sh"}

STAGING_RE = re.compile(r"staging\.themarketrobo\.com", re.I)
RIGHTS_RE = re.compile(r"all\s+rights\s+reserved", re.I)
PROP_RE = re.compile(r'^\s*#property\s+copyright\s+"([^"]*)"', re.M)

fails = []
notes = []


def fail(msg):
    fails.append(msg)


def read_bytes(path):
    try:
        with open(path, "rb") as fh:
            return fh.read()
    except OSError:
        return None


def decode(raw):
    if raw[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return raw.decode("utf-16", "replace")
    return raw.decode("utf-8-sig", "replace")


stock = [l for l in os.environ["STOCK"].splitlines() if l.strip()]
ours = [l for l in os.environ["OURS"].splitlines() if l.strip()]
tracked = [p.decode("utf-8", "surrogateescape")
           for p in subprocess.check_output(["git", "ls-files", "-z"]).split(b"\0") if p]
if not stock:
    fail("tools/gen-third-party.sh --stock-paths printed nothing: the gate would examine nothing")
if not ours:
    fail("tools/gen-third-party.sh --ours printed nothing: the gate would examine nothing")

# ── 1. LICENSE and its pin ────────────────────────────────────────────────────────
holder = None
lic = read_bytes("LICENSE")
pin_raw = read_bytes("tools/licence.sha256")
if pin_raw is None:
    fail("tools/licence.sha256 is missing (the pin LICENSE is compared with)")
if lic is None:
    fail("LICENSE is missing")
else:
    if pin_raw is not None:
        parts = pin_raw.decode("utf-8", "replace").split()
        want = parts[0].lower() if parts else ""
        got = hashlib.sha256(lic).hexdigest()
        if not re.fullmatch(r"[0-9a-f]{64}", want):
            fail("tools/licence.sha256 does not start with a SHA-256 (64 hex digits)")
        elif got != want:
            fail("LICENSE sha256 %s differs from tools/licence.sha256 %s: a change to the "
                 "licence is a two-file change, and the owner signs the texts off first (E-5)"
                 % (got, want))
    text = decode(lic)
    for line in text.splitlines():
        if line.strip():
            holder = line.strip()
            break
    if not holder or not holder.startswith("Copyright "):
        fail("LICENSE must open with its copyright line (\"Copyright <year>, <holder>\"); "
             "found %r" % holder)
        holder = None

    # ── 2. the scope: our folders named, no stock path named ───────────────────────
    for folder in FOLDERS:
        if folder not in text:
            fail("LICENSE does not name our folder %s (its scope paragraph must)" % folder)
    for prefix in stock:
        token = re.compile(r"(?<![A-Za-z0-9_.\-])" + re.escape(prefix) + r"(?![A-Za-z0-9_\-])")
        if token.search(text):
            fail("LICENSE names the stock path %s: the licence covers our folders only, and "
                 "THIRD-PARTY.md says what the rest is" % prefix)

    # ── 3. the same text as the SDK's ──────────────────────────────────────────────
    sdk = read_bytes(SDK_LICENSE)
    if sdk is None:
        notes.append("the SDK checkout is absent (%s): LICENSE's text was NOT compared with the SDK's; "
                     "its pin still holds. tools/verify-local.sh compares it." % SDK_LICENSE)
    else:
        marker = b"SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception"
        i_sdk, i_ours = sdk.find(marker), lic.find(marker)
        if i_sdk < 0 or i_ours < 0:
            fail("the SPDX line is missing from %s" % ("LICENSE" if i_ours < 0 else SDK_LICENSE))
        elif lic[i_ours:] != sdk[i_sdk:]:
            fail("LICENSE's text from its SPDX line on differs from the SDK's %s: the two "
                 "licences must carry the same text" % SDK_LICENSE)

# ── 4. THIRD-PARTY.md is the generated statement ────────────────────────────────────
if os.environ["GEN_RC"] != "0":
    fail("THIRD-PARTY.md: " + os.environ["GEN_OUT"].strip())

# ── 5. SPDX line, holder line and #property copyright in the sample sources ─────────
samples = [p for p in tracked if p.startswith(SAMPLE_DIRS) and p.endswith(SAMPLE_SOURCES)]
for p in FOUR:
    if p not in samples:
        fail("%s is not tracked: the gate expects the four sample sources" % p)
if not samples:
    fail("no tracked sample source found: the gate would examine nothing")
for rel in samples:
    raw = read_bytes(rel)
    if raw is None:
        continue
    text = decode(raw)
    head = [l.strip() for l in text.splitlines()[:HEAD_LINES]]
    if SPDX not in head:
        fail("%s: no line `%s` in its first %d lines" % (rel, SPDX, HEAD_LINES))
    if holder and not any(holder in l for l in head):
        fail("%s: its header does not carry the holder line from LICENSE (%s)" % (rel, holder))
    m = PROP_RE.search(text)
    if holder and m and m.group(1) != holder:
        fail("%s: its #property copyright is %r, not the holder line %r" % (rel, m.group(1), holder))

# ── 6. "All rights reserved" and the staging host, in our own files only ────────────
scanned = 0
for rel in ours:
    if rel in SELF:
        continue
    raw = read_bytes(rel)
    if raw is None:
        continue
    scanned += 1
    for n, line in enumerate(decode(raw).splitlines(), 1):
        if RIGHTS_RE.search(line):
            fail("%s:%d says \"All rights reserved\"; our files are under LICENSE" % (rel, n))
        if STAGING_RE.search(line):
            fail("%s:%d names the retired staging host; develop in the Strategy Tester or "
                 "against production with a test license" % (rel, n))

if fails:
    print("gate-licence-files: FAIL — %d finding(s):" % len(fails))
    for f in fails:
        print("  - " + f)
    for n in notes:
        print("  note: " + n)
    sys.exit(1)
for n in notes:
    print("gate-licence-files: NOTE — " + n)
print("gate-licence-files: PASS — LICENSE matches its pin and names only our folders (%d stock "
      "prefixes checked), THIRD-PARTY.md matches the tree, %d sample sources carry the SPDX and "
      "holder lines, %d of our files scanned for \"All rights reserved\" and the staging host."
      % (len(stock), len(samples), scanned))
PY
