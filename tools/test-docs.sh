#!/usr/bin/env bash
# tools/test-docs.sh — this repository's documents say what is there.
#
# README.md is what a developer starts from, and CLAUDE.md what a maintainer does. This compares them,
# COMPILE_VERIFICATION.md and THIRD-PARTY.md with the files they speak of. (The SDK's own documents
# have a test of their own: Include/themarketrobo/tools/test-docs.sh.)
#
#   1. Links. Each one leads to a file, and its #part to a heading there.
#   2. Tools. Each script of tools/ that a document names is there.
#   3. MetaTrader's settings and functions. The README names the setting an indicator needs, and says
#      of an indicator's removal on MetaTrader 4 what the SDK's platform header does.
#   4. The download. The README names the archive that tools/build-release-archive.sh writes.
#   5. The aws repository. What CLAUDE.md says of the SDK integrator and of its tests is so there.
#
# A link into another repository, and all of 5, need that repository beside this one, as it is on a
# developer's machine in hub. Where it is not, the test says what it left out.
#
# Local-only: tools/verify-local.sh runs it as the `docs` gate. Exit 0 = pass, 1 = fail.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 not found on PATH (this test reads the documents with it)."
  exit 1
fi

exec python3 -I - "$ROOT" <<'PY'
import json
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
sdk = root / "Include/themarketrobo"
if not (sdk / "TheMarketRobo_SDK.mqh").is_file():
    print("ERROR: the SDK is not checked out: git submodule update --init Include/themarketrobo")
    sys.exit(1)
failures = []


def check(ok, what, places=()):
    print(f"  {'ok  ' if ok else 'FAIL'} {what}")
    for place in places:
        print(f"         {place}")
    if not ok:
        failures.append(what)


# CHANGELOG.md is written by release-please.
text = {p.name: p.read_text(encoding="utf-8") for p in sorted(root.glob("*.md")) if p.name != "CHANGELOG.md"}
prose = {name: re.sub(r"```.*?```", lambda m: re.sub(r"[^\n]", " ", m.group()), t, flags=re.S) for name, t in text.items()}


def find(pattern, texts):
    """(document:line, match) of every place."""
    for name, t in texts.items():
        for m in re.finditer(pattern, t):
            yield f"{name}:{t.count(chr(10), 0, m.start()) + 1}", m


def anchors(markdown):
    """The #parts that GitHub makes of a document's headings."""
    return {
        re.sub(r"[^\w\- ]", "", re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", h).replace("`", "").strip().lower()).replace(" ", "-")
        for h in re.findall(r"^#{1,6}[ \t]+(.+?)[ \t]*$", re.sub(r"```.*?```", "", markdown, flags=re.S), re.M)
    }


print("1. links")
links, dead, elsewhere = 0, [], set()
for place, m in find(r"\]\(([^)\s]+)\)", prose):
    target = m.group(1)
    if re.match(r"[a-z]+:", target):
        continue
    path, _, part = target.partition("#")
    if path.startswith("../"):
        beside = root.parent / path.split("/")[1]
        if not beside.exists() or (beside.is_dir() and not any(beside.iterdir())):
            elsewhere.add("/".join(path.split("/")[:2]))
            continue
    links += 1
    file = (root / path).resolve() if path else root / place.rsplit(":", 1)[0]
    if not file.exists() or (part and file.suffix == ".md" and part not in anchors(file.read_text(encoding="utf-8"))):
        dead.append(f"{place} {target}")
check(links > 10 and not dead, f"each one leads somewhere ({links} read)", dead)
if elsewhere:
    print(f"  NOTE not beside this repository, so not read: {', '.join(sorted(elsewhere))}")

print("2. tools")
named = [(place, m.group(1)) for place, m in find(r"(?<![\w/])((?:Include/themarketrobo/)?tools/[\w./-]+\w)", text)]
gone = [f"{place} {path}" for place, path in named if not (root / path).exists()]
check(len(named) > 20 and not gone, f"each file of tools/ that is named is there ({len(named)} read)", gone)

print("3. MetaTrader")
readme = text["README.md"]
check("Allow DLL imports" in readme, "README.md names the setting an indicator needs (\"Allow DLL imports\")")
platform = (sdk / "TMR_Platform.mqh").read_text(encoding="utf-8")
old = re.search(r"bool TMR_ChartIndicatorDelete\(.*?(?=bool TMR_ChartIndicatorDelete\()", platform, re.S)
tries = bool(old and re.search(r"=\s*ChartIndicatorDelete\(", old.group()))
denied = [f"README.md: {s.strip()}" for s in re.split(r"(?<=[.!?])\s", readme)
          if "ChartIndicatorDelete" in s and re.search(r"(?i)MQL5-only|not (?:support|exist)", s)]
check(tries and not denied, "it does not deny MetaTrader 4 a removal that the SDK tries there", denied)

print("4. the download")
script = (root / "tools/build-release-archive.sh").read_text(encoding="utf-8")
name = re.search(r'^name = f"([\w-]+-)\{version\}\.zip"$', script, re.M)
section = re.search(r"^## Download without git\n(.*?)(?=^## )", readme, re.M | re.S)
check(bool(name and section and f"{name.group(1)}<version>.zip" in section.group(1)),
      "README.md names the archive" + (f" ({name.group(1)}<version>.zip)" if name else ""))

print("5. the aws repository")
integrator = root.parent / "aws/src/endpoints/common/sdk-integrator"
if not (integrator / "src").is_dir():
    print("  NOTE not beside this repository, so not read")
else:
    smallest, compares = None, False
    for path in sorted((integrator / "src").rglob("*.ts")):
        for line in path.read_text(encoding="utf-8").splitlines():
            if "MIN_REQUIRED_SDK_VERSION" in line:
                value = re.search(r"const MIN_REQUIRED_SDK_VERSION = '([\d.]+)'", line)
                smallest = value.group(1) if value else smallest
                compares |= bool(re.search(r"(?i)[<>]=?\s*MIN_REQ|SDK_VERSION\s*[<>]|compare|semver|satisfies|\bif\b", line))
    wrong = []
    for place, m in find(r"[^\n]*MIN_REQUIRED_SDK_VERSION[^\n]*", text):
        parts = [m.group()] if m.group().startswith("|") else re.split(r"(?<=[.;:])\s", m.group())
        wrong += [f"{place} {p[-160:]}" for p in parts
                  if "MIN_REQUIRED_SDK_VERSION" in p and not compares and re.search(r"\brefuses?\b", p)]
    check(smallest is not None and not wrong, "MIN_REQUIRED_SDK_VERSION: the documents say what the integrator does with it", wrong)
    row = re.search(r"^\|[^\n]*`MIN_REQUIRED_SDK_VERSION`[^\n]*$", text["CLAUDE.md"], re.M)
    check(bool(row and smallest and f"`{smallest}`" in row.group()), f"and its value ({smallest})")
    jest = json.loads((integrator / "package.json").read_text(encoding="utf-8")).get("devDependencies", {}).get("jest", "")
    major = int((re.search(r"\d+", jest) or [0])[0])
    flag = "--testPathPatterns" if major >= 30 else "--testPathPattern"
    flags = [(place, m.group()) for place, m in find(r"--testPathPatterns?\b", text)]
    old_flag = [f"{place} {f}" for place, f in flags if f != flag]
    check(bool(flags) and not old_flag, f"the test command is one that its Jest ({jest or 'none'}) takes", old_flag)

if failures:
    print(f"docs: FAIL — {len(failures)} check(s) failed")
    sys.exit(1)
print("docs: PASS")
PY
