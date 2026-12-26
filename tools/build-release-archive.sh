#!/usr/bin/env bash
# tools/build-release-archive.sh — the archive of a release for developers who do not use git.
#
#   bash tools/build-release-archive.sh              writes it to this repository's root folder
#   bash tools/build-release-archive.sh --out DIR    writes it to DIR
#
# GitHub's own "Source code" downloads leave a submodule's folder empty, so nothing compiles from
# them. This writes mql5-sample-lib-with-sdk-<version>.zip: the samples and the SDK, each in its
# folder of MetaTrader's data folder (Experts/, Indicators/, Include/themarketrobo/).
#
#   - <version> is the archived SDK's TMKR_SDK_VERSION. Where the commit has a release tag, the two
#     must agree.
#   - The files are those of the commit that is checked out, and of the SDK commit it points at. A
#     change that is not committed does not get in, nor does an SDK checkout on another commit; the
#     script says so.
#   - Left out: what only builds or checks the two repositories (LEFT_OUT below, and each name that
#     starts with a dot).
#   - The same commit gives the same archive.
#
# It publishes nothing. A person attaches the file to the release, from a checkout of its tag.
# Test: tools/test-build-release-archive.sh.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT"
case "$#:${1-}" in
  0:) ;;
  2:--out) OUT="$2" ;;
  *) echo "usage: bash tools/build-release-archive.sh [--out DIR]"; exit 2 ;;
esac
[ -d "$OUT" ] || { echo "ERROR: $OUT is not a folder."; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found on PATH (it writes the archive)."; exit 1; }

exec python3 -I - "$ROOT" "$OUT" <<'PY'
import hashlib
import io
import os
import re
import subprocess
import sys
import tarfile
import time
import zipfile

root, out = sys.argv[1:]
SDK = "Include/themarketrobo"
LEFT_OUT = {"tools", "CLAUDE.md", "SDK_RELEASE_PENDING.md", "release-please-config.json"}


def stop(why):
    print(f"ERROR: {why}")
    sys.exit(1)


def git(*args, at=root):
    run = subprocess.run(["git", "-C", at, *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return run.stdout if run.returncode == 0 else None


def files(commit, at=root):
    """{path: content} of a commit, without what is left out."""
    tar = git("archive", "--format=tar", commit, at=at)
    if tar is None:
        stop(f"git could not read the files of {commit} in {at}.")
    with tarfile.open(fileobj=io.BytesIO(tar)) as entries:
        return {
            e.name: entries.extractfile(e).read()
            for e in entries
            if e.isfile() and not e.name.startswith(".") and e.name.split("/")[0] not in LEFT_OUT
        }


head = git("rev-parse", "HEAD")
if head is None:
    stop(f"{root} is not a git repository with a commit.")
head = head.decode().strip()
entry = (git("ls-tree", "HEAD", "--", SDK) or b"").decode().split()
if entry[:2] != ["160000", "commit"]:
    stop(f"this commit has no submodule at {SDK}.")
pointer = entry[2]
sdk = os.path.join(root, SDK)
inside = (git("rev-parse", "--show-toplevel", at=sdk) or b"").decode().strip()
if not inside or os.path.realpath(inside) != os.path.realpath(sdk) or git("cat-file", "-e", pointer + "^{commit}", at=sdk) is None:
    stop(f"the SDK's commit {pointer[:12]} is not here. Fetch it: git submodule update --init {SDK}")

content = files(head)
content.update({f"{SDK}/{name}": body for name, body in files(pointer, sdk).items()})
define = re.search(rb'^#define\s+TMKR_SDK_VERSION\s+"(\d+\.\d+\.\d+)"', content.get(f"{SDK}/Core/CSDKConstants.mqh", b""), re.M)
if not define:
    stop("the SDK's Core/CSDKConstants.mqh has no version (TMKR_SDK_VERSION).")
version = define.group(1).decode()

tags = [t for t in (git("tag", "--points-at", "HEAD") or b"").decode().split() if re.fullmatch(r"v\d+\.\d+\.\d+", t)]
if tags and f"v{version}" not in tags:
    stop(f"this commit is released as {', '.join(tags)}, but its SDK is {version}.")

name = f"mql5-sample-lib-with-sdk-{version}.zip"
stamp = time.gmtime(int(git("log", "-1", "--format=%ct")))[:6]
memory = io.BytesIO()
with zipfile.ZipFile(memory, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
    for path in sorted(content):
        info = zipfile.ZipInfo(path, date_time=stamp)
        info.compress_type = zipfile.ZIP_DEFLATED
        info.create_system = 3
        info.external_attr = 0o100644 << 16
        archive.writestr(info, content[path])
path = os.path.join(out, name)
with open(path + ".part", "wb") as fh:
    fh.write(memory.getvalue())
os.replace(path + ".part", path)

print(name)
print(f"  samples  {head[:12]}  {tags[0] if len(tags) == 1 else ', '.join(tags) or 'no release tag'}")
print(f"  SDK      {pointer[:12]}  {version}")
print(f"  files    {len(content)}, {len(memory.getvalue()) // 1024} KB")
print(f"  sha256   {hashlib.sha256(memory.getvalue()).hexdigest()}")
if git("status", "--porcelain", "--ignore-submodules=all"):
    print("  NOTE     there are changes that are not committed: they are not in it.")
if (git("rev-parse", "HEAD", at=sdk) or b"").decode().strip() != pointer:
    print("  NOTE     the SDK checkout is on another commit: the archive has the one this commit points at.")
if not tags:
    print("  NOTE     only an archive that is built at a release's tag belongs to that release.")
print("Nothing is published.")
PY
