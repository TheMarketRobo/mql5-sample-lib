#!/usr/bin/env bash
# secret-scan.sh — gitleaks over every file git would commit, against this repo's .gitleaks.toml.
#
# One script, two callers: the `secret-scan` job (.github/workflows/secret-scan.yml) and the local
# preflight (verify:local). It answers one question: does the tree this branch would merge hold
# a credential? So it scans
#   * every TRACKED file, plus every untracked file .gitignore does not exclude (what the next
#     `git add -A` would commit). A gitignored file (.env.local, .vercel/, build output) is never
#     read: it is not in the repository, and reading it on a laptop would turn the gate red on a
#     secret CI can never see.
#   * never a submodule's files unless --submodules is given: a gitlink is another repository.
# copied into a scratch directory, with the default gitleaks rules plus the allowlist in
# .gitleaks.toml. No inline `gitleaks:allow` comment and no .gitleaksignore file is honoured:
# every exception lives in .gitleaks.toml, where a reviewer reads it with its reason.
#
# Before its verdict means anything, it proves the gate can refuse: a dummy PEM private-key
# block, assembled here at run time (so this file holds none), is scanned with the same config
# and must be refused under rule `private-key`. A config that allowlists too much fails here.
#
# UTF-16 text (a BOM of FF FE or FE FF) is transcoded to UTF-8 in the scratch copy first:
# gitleaks' rules are byte patterns, and no rule matches UTF-16 text.
#
# Usage: bash <this script> [--submodules]   (--submodules: also every checked-out submodule's
#        tracked files; a submodule that is not checked out is an error, never a silent skip)
# A sparse checkout: pictures may be missing, because gitleaks opens none, and a key in one picture of
# each kind proves it at every such run. Any other missing file is exit 2 in CI, and named elsewhere.
# A file that gitleaks skips for its name is scanned by content: skipped-by-name.py, beside this file.
# Needs: git, gitleaks (CI pins the version and sha256 in secret-scan.yml), python3, tar.
# Exit:  0 clean · 1 a finding (its value redacted) · 2 the gate could not run.
set -uo pipefail

SUBMODULES=0
for arg in "$@"; do
  case "$arg" in
    --submodules) SUBMODULES=1 ;;
    -h | --help) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 0 ;;
    *) echo "secret-scan: unknown argument: $arg" >&2; exit 2 ;;
  esac
done

die() { echo "secret-scan: ERROR — $*" >&2; exit 2; }

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git work tree"
CONFIG="$ROOT/.gitleaks.toml"
[ -f "$CONFIG" ] || die "$CONFIG is missing"
for tool in gitleaks python3 tar; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool is not on PATH"
done

WORK="$(mktemp -d "${TMPDIR:-/tmp}/secret-scan.XXXXXX")" || die "mktemp failed"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/tree" "$WORK/canary" "$WORK/no-ignore-file"

# gitleaks with every exception channel but the config closed. Exit 3 means "found a leak", so
# a crash (exit 1, gitleaks' own error code) can never read as either verdict.
scan() { # <dir> <report.json>
  (cd "$1" && gitleaks dir . --config "$CONFIG" --ignore-gitleaks-allow \
    --gitleaks-ignore-path "$WORK/no-ignore-file" --redact --no-banner --no-color \
    --exit-code 3 --report-format json --report-path "$2" --log-level warn "${@:3}")
}

# 1. The canary. Assembled from pieces so neither this file nor any repo file holds a PEM block.
dashes='-----'
body=''
for _ in 1 2 3 4 5 6 7 8; do body="${body}Q2FuYXJ5"; done
printf '%sBEGIN RSA PRIVATE KEY%s\n%s\n%s\n%sEND RSA PRIVATE KEY%s\n' \
  "$dashes" "$dashes" "$body" "$body" "$dashes" "$dashes" >"$WORK/canary/canary.txt"
scan "$WORK/canary" "$WORK/canary.json" >"$WORK/canary.log" 2>&1
rc=$?
if [ "$rc" -ne 3 ] || ! grep -q '"RuleID": *"private-key"' "$WORK/canary.json" 2>/dev/null; then
  cat "$WORK/canary.log" >&2
  die "the canary was NOT refused (gitleaks exit $rc): this config cannot catch a private key"
fi

# 2. The files git would commit. NUL-separated end to end, so no file name can split.
gitlinks="$(git -C "$ROOT" ls-files -s | awk '$1 == "160000" { sub(/^[^\t]*\t/, ""); print }')"
if [ "$SUBMODULES" -eq 1 ] && [ -n "$gitlinks" ]; then
  while IFS= read -r g; do
    [ -e "$ROOT/$g/.git" ] || die "submodule $g is not checked out (CI: checkout with submodules: true)"
  done <<EOF
$gitlinks
EOF
  listed() { git -C "$ROOT" ls-files -z --cached --recurse-submodules; }
else
  listed() { git -C "$ROOT" ls-files -z --cached; }
fi
{ listed && git -C "$ROOT" ls-files -z --others --exclude-standard; } >"$WORK/listed.z" ||
  die "git ls-files failed"
sort -zu "$WORK/listed.z" |
  while IFS= read -r -d '' f; do
    # A gitlink is a directory (skipped by -f); a symlink is not followed; a tracked file
    # deleted in the working tree is not there to commit. The ./ prefix keeps tar from
    # reading a name that starts with '-' as an option.
    if [ -f "$ROOT/$f" ] && [ ! -L "$ROOT/$f" ]; then printf './%s\0' "$f"; fi
  done >"$WORK/files.z"
nfiles="$(tr -cd '\0' <"$WORK/files.z" | wc -c | tr -d ' ')"
[ "$nfiles" -gt 0 ] || die "no file to scan"

# What a sparse checkout left out (git tags it S). CI leaves the pictures out (hub #583): they are most of what a whole
# checkout downloads, and gitleaks opens none. Both halves are checked, so no scan reads less than it says.
npictures=0 nlost=0 lost=''
while IFS= read -r -d '' f; do
  case "$f" in
    'S '*.png | 'S '*.jpg | 'S '*.jpeg) npictures=$((npictures + 1)) ;;
    'S '*) nlost=$((nlost + 1)); [ "$nlost" -gt 3 ] || lost="$lost ${f#S }" ;;
  esac
done < <(git -C "$ROOT" ls-files -z -t --cached)
if [ "$nlost" -gt 0 ]; then
  lost="$nlost $([ "$nlost" -eq 1 ] && echo 'file is' || echo 'files are') not checked out:$lost$([ "$nlost" -le 3 ] || echo ' …')"
  [ "${CI:-}" != true ] || die "$lost. A scan in CI reads every file but the pictures."
  echo "secret-scan: ⚠️ $lost, so NOT scanned here. CI scans every one." >&2
fi
if [ "$npictures" -gt 0 ]; then
  mkdir -p "$WORK/pictures"
  for e in png jpg jpeg; do cp "$WORK/canary/canary.txt" "$WORK/pictures/canary.$e"; done
  scan "$WORK/pictures" "$WORK/pictures.json" >"$WORK/pictures.log" 2>&1 ||
    die "$npictures pictures are not checked out, and this gitleaks opens pictures: check the whole tree out"
  echo "secret-scan: $npictures pictures are not checked out, and gitleaks opens none (tried with a key in each kind)"
fi
(cd "$ROOT" && tar -c --null -T "$WORK/files.z" -f -) | (cd "$WORK/tree" && tar -x -f -) ||
  die "copying the files into the scratch tree failed"

ntranscoded="$(python3 - "$WORK/tree" <<'PY'
import os, sys
n = 0
for d, _, files in os.walk(sys.argv[1]):
    for name in files:
        p = os.path.join(d, name)
        with open(p, "rb") as h:
            raw = h.read()
        if raw[:2] in (b"\xff\xfe", b"\xfe\xff"):
            with open(p, "w", encoding="utf-8", newline="") as h:
                h.write(raw.decode("utf-16", "replace"))
            n += 1
print(n)
PY
)" || die "transcoding UTF-16 files failed"

echo "secret-scan: $(gitleaks version) · ${CONFIG#"$ROOT"/} · $nfiles files (${ntranscoded} UTF-16 transcoded)"
echo "secret-scan: canary refused (rule private-key): the gate can refuse a key"

scan "$WORK/tree" "$WORK/report.json" --verbose
rc=$?
# What gitleaks never opens for its name (a text file called a.png, an .svg, a lock file; hub #602): always
# asked, so one run names every finding.
by_content() { python3 "$(dirname "${BASH_SOURCE[0]}")/skipped-by-name.py" --root "$1" --tree; }
by_content "$ROOT"
rc_names=$?
if [ "$SUBMODULES" -eq 1 ] && [ -n "$gitlinks" ]; then
  while IFS= read -r g; do
    echo "secret-scan: and in $g:"
    by_content "$ROOT/$g" || rc_names=$?
  done <<EOF
$gitlinks
EOF
fi
case "$rc" in
  0)
    echo "secret-scan: $([ "$rc_names" -eq 0 ] && echo PASS || echo 'gitleaks itself') — no finding in $nfiles files"
    exit "$rc_names"
    ;;
  3)
    python3 - "$WORK/report.json" <<'PY' || true
import json, sys, collections
rows = json.load(open(sys.argv[1]))
print(f"secret-scan: FAIL — {len(rows)} finding(s), values redacted:")
for rule, n in sorted(collections.Counter(r["RuleID"] for r in rows).items()):
    print(f"  {rule}: {n}")
for r in rows:
    print(f"  {r['RuleID']:24s} {r['File']}:{r['StartLine']}")
print("A real credential: remove it AND rotate it — it is already in the history you pushed.")
print("A false positive: add the narrowest allowlist row to .gitleaks.toml, with its reason.")
PY
    exit 1
    ;;
  *) die "gitleaks exited $rc" ;;
esac
