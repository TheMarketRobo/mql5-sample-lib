#!/usr/bin/env bash
# tools/gate-licence-files.sh — every file in this repository is ours, under one licence, and
# nobody else's file comes back (gap 17, block B3, and counsel's answer L3; plan
# gap-closure-7-ownership-and-developers).
#
# ONE implementation, called by BOTH .github/workflows/ci.yml (a second step of the job
# `secret-defaults`, so no new required context exists — the same shape as the SDK's gate of
# the same name) and tools/verify-local.sh.
#
# ── WHAT IT DEFENDS ──────────────────────────────────────────────────────────────────
# This repository is PUBLIC. Up to 1.5.1, 687 of its 733 files were MetaQuotes' standard
# library, examples and profiles, and no licence lets us publish them (counsel's answer L3 in
# hub's decision record 0003). 1.5.2 removed them, and LICENSE now covers every file here but
# the SDK. That sentence is true only while every file here is ours. The samples are still used
# inside a MetaTrader data folder, where MetaTrader puts those same files beside them, so one
# `git add -A` in such a folder would bring them all back. A published licence cannot be taken
# back for a released version, so the cheap time to catch a wrong file is here, before the
# merge that publishes it.
#
# It fails (exit 1, every finding printed) when:
#   1. LICENSE is missing, or its SHA-256 differs from tools/licence.sha256 (a re-pin is a
#      decision: the owner signs the texts off, errand E-5, not this script); or it does not
#      open with its copyright line.
#   2. LICENSE does not name each of our folders (OUR_FOLDERS below), or does not name
#      `Include/themarketrobo/`, the one thing it leaves out.
#   3. LICENSE's text from its SPDX line on differs from the SDK's own LICENSE, read from
#      the checked-out submodule. ("The same text as the SDK's.") A checkout without the
#      submodule prints a NOTE and does not compare; the pin in rule 1 still holds there. The
#      CI job checks the submodule out, so it compares.
#   4. THIRD-PARTY.md is missing, or does not say where the SDK's third-party notice is.
#   5. A tracked file is not ours:
#      a. it lies outside our folders and the root folder. The SDK is the one other entry, and
#         it must be a submodule pointer, never a copy of its files;
#      b. it is a compiled program (.ex4, .ex5), which nobody can read or check, or a macOS
#         folder file (.DS_Store);
#      c. it carries MetaQuotes' copyright notice or a GNU General Public License notice,
#         whatever its encoding. A notice is the word "copyright" and the name on one line, at
#         most 60 characters apart: in each of the 442 text files that 1.5.2 removed they were
#         at most 27 apart, and a document that only talks about MetaQuotes stays green.
#   6. One of the four sample sources, or any other .mq4/.mq5/.mqh file under
#      Experts/sample-ea/ or Indicators/sample-in/, lacks `// SPDX-License-Identifier:
#      Apache-2.0 WITH LLVM-exception` or the holder line (LICENSE's first line) in its
#      first 12 lines, or has a `#property copyright` naming anyone else ("one holder across
#      the files under one licence", decision record 0003), or names MetaQuotes at all: a
#      sample that is "based on" somebody's file is not ours to license.
#   7. A file says "All rights reserved" (any case) or names the retired staging host,
#      `staging.themarketrobo.com`.
#
# The gate's own text and its red-proof script name the phrases they search for, so rules 5c
# and 7 skip them.
#
# Portability: parsing is python3, never shell regex (the repo's other gates do the same).
# Encoding: it reads files as bytes and decodes in memory only; it writes nothing.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

python3 -I - "$ROOT" <<'PY'
import hashlib
import os
import re
import subprocess
import sys

os.chdir(sys.argv[1])

SPDX = "// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception"
HEAD_LINES = 12                      # an SPDX line sits directly under the header box
OUR_FOLDERS = ("Experts/sample-ea/", "Indicators/sample-in/", "tools/", ".github/", ".githooks/")
SAMPLE_DIRS = ("Experts/sample-ea/", "Indicators/sample-in/")
SAMPLE_SOURCES = (".mq4", ".mq5", ".mqh")
FOUR = ("Experts/sample-ea/SampleTMRBot.mq5", "Experts/sample-ea/SampleTMRBot.mq4",
        "Indicators/sample-in/SampleTMRZigZag.mq5", "Indicators/sample-in/SampleTMRZigZag.mq4")
SDK = "Include/themarketrobo"
SDK_LICENSE = SDK + "/LICENSE"
SDK_NOTICE = SDK + "/THIRD-PARTY-NOTICES.md"
SELF = {"tools/gate-licence-files.sh", "tools/test-gate-licence-files.sh"}

# Four files that rules 5a and 5b would refuse. Nobody named them when the stock files were
# removed, so they wait for the owner's answer. A line leaves this list with its file, and the
# list never grows: a new file that breaks rule 5 is removed, not listed.
WAITING_FOR_THE_OWNER = {
    ".DS_Store",
    "Include/.DS_Store",
    "Profiles/Charts/Default/chart01.chr",
    "Experts/sample-ea/SampleTMRBot.ex5",
}

STAGING_RE = re.compile(r"staging\.themarketrobo\.com", re.I)
RIGHTS_RE = re.compile(r"all\s+rights\s+reserved", re.I)
PROP_RE = re.compile(r'^\s*#property\s+copyright\s+"([^"]*)"', re.M)
METAQUOTES_RE = re.compile(r"metaquotes", re.I)
MQ_NOTICE_RE = re.compile(r"copyright[^\r\n]{0,60}metaquotes", re.I)
GPL_RE = re.compile(r"GNU\s+General\s+Public\s+License", re.I)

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


def plain(raw):
    """The ASCII a file holds, in UTF-8, Latin-1 or UTF-16 of either order, marked or not."""
    return raw.replace(b"\0", b"").decode("latin-1")


entries = []                         # (mode, path) of everything git tracks
for item in subprocess.check_output(["git", "ls-files", "-s", "-z"]).split(b"\0"):
    if item:
        meta, path = item.split(b"\t", 1)
        entries.append((meta.split()[0].decode(), path.decode("utf-8", "surrogateescape")))
pointers = [p for mode, p in entries if mode == "160000"]
tracked = [p for mode, p in entries if mode != "160000"]
if not tracked:
    fail("git tracks no file here: the gate would examine nothing")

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

    # ── 2. the scope: every folder of ours, and the one thing left out ─────────────
    for folder in OUR_FOLDERS:
        if folder not in text:
            fail("LICENSE does not name our folder %s (its scope paragraph must)" % folder)
    if SDK + "/" not in text:
        fail("LICENSE does not name %s/, the one thing its scope leaves out" % SDK)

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

# ── 4. THIRD-PARTY.md says where the one third-party notice is ──────────────────────
third = read_bytes("THIRD-PARTY.md")
if third is None:
    fail("THIRD-PARTY.md is missing")
elif SDK_NOTICE not in decode(third):
    fail("THIRD-PARTY.md does not name %s, where the notice of the file the SDK adapts is"
         % SDK_NOTICE)

# ── 5. every tracked file is ours ───────────────────────────────────────────────────
if pointers != [SDK]:
    fail("%s is not a submodule pointer, or not the only one (found: %s): the SDK is a "
         "repository of its own and its files are never copied here"
         % (SDK, ", ".join(pointers) or "none"))
for path in sorted(WAITING_FOR_THE_OWNER - set(tracked)):
    fail("%s is gone: take its line off WAITING_FOR_THE_OWNER in tools/gate-licence-files.sh" % path)
for rel in tracked:
    if rel not in WAITING_FOR_THE_OWNER:
        if "/" in rel and not rel.startswith(OUR_FOLDERS):
            fail("%s lies outside our folders (%s and the root folder): LICENSE covers every file "
                 "here, so only a file we wrote may be added, in one of them"
                 % (rel, ", ".join(OUR_FOLDERS)))
        if rel.lower().endswith((".ex4", ".ex5")):
            fail("%s is a compiled program: publish the source only" % rel)
        if os.path.basename(rel) == ".DS_Store":
            fail("%s is a macOS folder file" % rel)
    raw = read_bytes(rel)
    if raw is None or rel in SELF:
        continue
    found = plain(raw)
    if MQ_NOTICE_RE.search(found):
        fail("%s carries MetaQuotes' copyright notice: it is not ours to publish" % rel)
    if GPL_RE.search(found):
        fail("%s carries a GNU General Public License notice: it is not under LICENSE" % rel)

# ── 6. the sample sources: SPDX line, holder line, #property copyright, own work ────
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
    if METAQUOTES_RE.search(plain(raw)):
        fail("%s names MetaQuotes: a sample source is our own work, based on nobody's file" % rel)

# ── 7. "All rights reserved" and the staging host ───────────────────────────────────
scanned = 0
for rel in tracked:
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

if WAITING_FOR_THE_OWNER:
    notes.append("%d file(s) wait for the owner's answer: %s"
                 % (len(WAITING_FOR_THE_OWNER), ", ".join(sorted(WAITING_FOR_THE_OWNER))))
if fails:
    print("gate-licence-files: FAIL — %d finding(s):" % len(fails))
    for f in fails:
        print("  - " + f)
    for n in notes:
        print("  note: " + n)
    sys.exit(1)
for n in notes:
    print("gate-licence-files: NOTE — " + n)
print("gate-licence-files: PASS — LICENSE matches its pin and names our %d folders, all %d tracked "
      "files are ours (none outside our folders, none compiled, none with somebody else's notice, but "
      "for the %d listed), %d sample sources carry the SPDX and holder lines, %d files scanned for "
      "\"All rights reserved\" and the staging host."
      % (len(OUR_FOLDERS), len(tracked), len(WAITING_FOR_THE_OWNER), len(samples), scanned))
PY
