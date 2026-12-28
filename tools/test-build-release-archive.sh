#!/usr/bin/env bash
# tools/test-build-release-archive.sh — tools/build-release-archive.sh against this repository, and
# against a scratch one whose state each case sets.
#
#   1. this commit: one archive, named after the version of the SDK the commit points at. Unpacked, it
#      holds the four samples, the SDK's main header, and every file that these include but the
#      standard library's; both licences and the SDK's notice; every file its documents link to. Each
#      file is the committed one, byte for byte. Nothing in it only builds or checks a repository, and
#      nothing is compiled;
#   2. the files are the committed ones: a changed file, a new one and an SDK checkout on another
#      commit do not get in, and the script says so;
#   3. the same commit gives the same archive, byte for byte;
#   4. a commit whose release tag names another version is refused, and so is a checkout without the
#      SDK: no file is left behind;
#   5. it publishes nothing: `gh` and `curl` are never called.
#
# Local-only: tools/verify-local.sh runs it as the `release-archive` gate. Exit 0 = pass, 1 = fail.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/tools/build-release-archive.sh"
SDK="Include/themarketrobo"
WORK="$(mktemp -d)" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 not found on PATH (this test unpacks and reads the archive with it)."
  exit 1
fi
if [ ! -f "$SCRIPT" ]; then
  echo "FAIL: tools/build-release-archive.sh does not exist (nothing to test)."
  exit 1
fi

FAILS=0
check() { # <ok?> <what>
  if [ "$1" -eq 0 ]; then echo "  ok   $2"; else echo "  FAIL $2"; FAILS=$((FAILS + 1)); fi
}

# Fakes for the two programs that could publish something. Each call is written down and fails.
mkdir -p "$WORK/bin"
for program in gh curl; do
  printf '#!/bin/sh\necho "%s $*" >> "%s/published"\nexit 9\n' "$program" "$WORK" > "$WORK/bin/$program"
  chmod +x "$WORK/bin/$program"
done

build() { # <repository> <output folder> : its exit status, with what it printed in $WORK/out
  mkdir -p "$2"
  PATH="$WORK/bin:$PATH" bash "$1/tools/build-release-archive.sh" --out "$2" > "$WORK/out" 2>&1
}

# ── 1. this repository ────────────────────────────────────────────────────────────────
echo "this commit"
build "$ROOT" "$WORK/this"; rc=$?
check "$rc" "it builds (exit $rc)"
[ "$rc" -eq 0 ] || sed 's/^/         /' "$WORK/out"
POINTER="$(git -C "$ROOT" ls-tree HEAD -- "$SDK" | awk '{print $3}')"
VERSION="$(git -C "$ROOT/$SDK" show "$POINTER:Core/CSDKConstants.mqh" | sed -n 's/^#define TMKR_SDK_VERSION "\(.*\)"$/\1/p')"
NAME="mql5-sample-lib-with-sdk-$VERSION.zip"
[ -n "$VERSION" ] && [ "$(ls -A "$WORK/this")" = "$NAME" ]
check $? "one file, $NAME"

mkdir -p "$WORK/unpacked"
python3 -I - "$WORK/this/$NAME" "$WORK/unpacked" "$ROOT" "$SDK" <<'PY'
import hashlib
import os
import re
import subprocess
import sys
import zipfile

archive, folder, repository, sdk = sys.argv[1:]
bad = 0


def check(ok, what, places=()):
    global bad
    print(f"  {'ok  ' if ok else 'FAIL'} {what}")
    for place in places:
        print(f"         {place}")
    bad += not ok


try:
    zipfile.ZipFile(archive).extractall(folder)
except (OSError, zipfile.BadZipFile) as why:
    check(False, f"it unpacks ({why})")
    sys.exit(1)
files = sorted(os.path.relpath(os.path.join(at, name), folder) for at, _, names in os.walk(folder) for name in names)


def text(path):
    with open(os.path.join(folder, path), encoding="utf-8") as fh:
        return fh.read()


samples = [f"Experts/sample-ea/SampleTMRBot.mq{n}" for n in "45"] + [f"Indicators/sample-in/SampleTMRZigZag.mq{n}" for n in "45"]
wanted = [f"{sdk}/TheMarketRobo_SDK.mqh", *samples]
check(all(w in files for w in wanted), "the SDK's main header and the four samples", [w for w in wanted if w not in files])

STANDARD = re.compile(r"Object\.mqh|Arrays/\w+\.mqh")      # ships with MetaTrader: THIRD-PARTY.md
includes, absent = 0, []
for path in files:
    if not path.endswith((".mq4", ".mq5", ".mqh")):
        continue
    source = re.sub(r"//[^\n]*|/\*.*?\*/", " ", text(path), flags=re.S)
    for mark, name in re.findall(r'^[ \t]*#include[ \t]+([<"])([^>"]+)[>"]', source, re.M):
        includes += 1
        name = name.replace("\\", "/")
        at = f"Include/{name}" if mark == "<" else os.path.normpath(os.path.join(os.path.dirname(path), name))
        if at not in files and not (mark == "<" and STANDARD.fullmatch(name)):
            absent.append(f"{path}: {name}")
check(includes > 20 and not absent, f"every file they include, or MetaTrader has it ({includes} read)", absent)

wanted = ["LICENSE", "THIRD-PARTY.md", f"{sdk}/LICENSE", f"{sdk}/THIRD-PARTY-NOTICES.md"]
check(all(w in files for w in wanted), "both licences and both third-party documents", [w for w in wanted if w not in files])

links, dead = 0, []
for path in files:
    if path.endswith(".md"):
        for target in re.findall(r"\]\(([^)\s]+)\)", re.sub(r"```.*?```", "", text(path), flags=re.S)):
            if re.match(r"[a-z]+:|#", target):
                continue
            links += 1
            at = os.path.normpath(os.path.join(folder, os.path.dirname(path), target.split("#")[0]))
            if not os.path.exists(at):
                dead.append(f"{path}: {target}")
check(links > 20 and not dead, f"every file its documents link to ({links} read)", dead)

ours = re.compile(r"(^|/)(\.[^/]*|tools|CLAUDE\.md|SDK_RELEASE_PENDING\.md|release-please-config\.json)(/|$)|\.ex[45]$")
extra = [f for f in files if ours.search(f)]
check(not extra, "nothing that only builds or checks a repository, and nothing compiled", extra)


def committed(at, commit, folder=""):
    """{path: git's id of its content} of a commit."""
    rows = subprocess.run(["git", "-C", at, "ls-tree", "-r", "-z", commit], check=True, stdout=subprocess.PIPE)
    rows = [row.split("\t", 1) for row in rows.stdout.decode().split("\0") if row]
    return {folder + name: about.split()[2] for about, name in rows}


def content(path):
    with open(os.path.join(folder, path), "rb") as fh:
        body = fh.read()
    return hashlib.sha1(b"blob %d\0" % len(body) + body).hexdigest()


ids = committed(repository, "HEAD")
ids.update(committed(f"{repository}/{sdk}", ids[sdk], f"{sdk}/"))
sources = [s for s in ids if s.endswith((".mq4", ".mq5", ".mqh")) and not s.startswith(("tools/", f"{sdk}/tools/"))]
absent = [s for s in sources if s not in files]
check(len(sources) > 20 and not absent, f"all {len(sources)} MQL files of the two commits", absent)
other = [f for f in files if content(f) != ids.get(f)]
check(not other, f"each of its {len(files)} files as it was committed", other)
sys.exit(1 if bad else 0)
PY
check $? "the archive is whole"

# ── 2 to 4. a scratch repository with a small SDK ─────────────────────────────────────
commit() { # <repository> <message>
  git -C "$1" -c core.hooksPath=/dev/null add -A \
    && git -C "$1" -c core.hooksPath=/dev/null -c user.name=test -c user.email=test@example.invalid \
         -c commit.gpgsign=false commit -q -m "$2"
}
version_file() { printf '#define TMKR_SDK_VERSION "%s"\n' "$1" > "$LIB/$SDK/Core/CSDKConstants.mqh"; }
point() { # the library points at the commit its SDK checkout is on
  git -C "$LIB" update-index --add --cacheinfo "160000,$(git -C "$LIB/$SDK" rev-parse HEAD),$SDK"
}
holds() { # <archive> <file> <words> : the file is in the archive and has these words
  python3 -I -c 'import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
sys.exit(0 if sys.argv[2] in z.namelist() and sys.argv[3] in z.read(sys.argv[2]).decode() else 1)' "$@"
}

LIB="$WORK/library"
mkdir -p "$LIB/tools" "$LIB/Experts" "$LIB/$SDK/Core"
cp "$SCRIPT" "$LIB/tools/"
git -C "$LIB" init -q && git -C "$LIB/$SDK" init -q
version_file 9.8.7
echo 'first' > "$LIB/$SDK/Header.mqh"
commit "$LIB/$SDK" 'the first SDK'
echo 'first' > "$LIB/Experts/Sample.mq5"
printf '/%s/\n' "$SDK" > "$LIB/.git/info/exclude"      # git add -A would add its files, not the pointer
point && commit "$LIB" 'the samples'

echo "what is not committed"
echo 'changed' > "$LIB/Experts/Sample.mq5"
echo 'new' > "$LIB/Experts/New.mq5"
version_file 9.9.0
echo 'second' > "$LIB/$SDK/Header.mqh"
commit "$LIB/$SDK" 'the second SDK'
build "$LIB" "$WORK/scratch"; rc=$?
Z="$WORK/scratch/mql5-sample-lib-with-sdk-9.8.7.zip"
[ "$rc" -eq 0 ] && [ -f "$Z" ]; check $? "the version is the one of the SDK the commit points at"
holds "$Z" Experts/Sample.mq5 first && holds "$Z" "$SDK/Header.mqh" first; check $? "the files are the committed ones"
! holds "$Z" Experts/New.mq5 '' || false; check $? "a file that is not committed is not in it"
grep -q 'not committed' "$WORK/out" && grep -q 'another commit' "$WORK/out"; check $? "the script says both"

echo "twice"
sleep 2      # an archive counts time in steps of two seconds
build "$LIB" "$WORK/again" && cmp -s "$Z" "$WORK/again/mql5-sample-lib-with-sdk-9.8.7.zip"
check $? "the same commit gives the same archive"

echo "refused"
git -C "$LIB" tag v9.9.9
build "$LIB" "$WORK/tagged"; rc=$?
[ "$rc" -ne 0 ] && [ -z "$(ls -A "$WORK/tagged")" ] && grep -q 'v9.9.9' "$WORK/out"
check $? "a release tag that names another version"
git -C "$LIB" tag v9.8.7
git -C "$LIB" tag -d v9.9.9 >/dev/null
build "$LIB" "$WORK/release"; check $? "and the right tag builds"
git -C "$LIB" tag -d v9.8.7 >/dev/null
mv "$LIB/$SDK" "$WORK/sdk-away" && mkdir "$LIB/$SDK"
build "$LIB" "$WORK/without"; rc=$?
[ "$rc" -ne 0 ] && [ -z "$(ls -A "$WORK/without")" ] && grep -q 'git submodule update --init' "$WORK/out"
check $? "a checkout without the SDK, with the command that brings it"

echo "published"
[ ! -e "$WORK/published" ]; check $? "nothing"
[ ! -e "$WORK/published" ] || sed 's/^/         /' "$WORK/published"

if [ "$FAILS" -ne 0 ]; then
  echo "release-archive: FAIL — $FAILS check(s) failed"
  exit 1
fi
echo "release-archive: PASS"
