#!/usr/bin/env bash
# tools/test-annotate-tag.sh — tools/annotate-tag.sh against a fake `gh` (D-16, hub plan
# fleet-zero-2026-12). No network: the fake keeps the tag ref and the tag objects in files and
# logs every call, so each case can say which writes happened.
#
#   1. a lightweight tag at the release commit: one POST, one PATCH, the ref names the new tag
#      object, and that object peels to the same commit;
#   2. a tag already annotated at that commit: no write;
#   3. a tag that moved off the expected commit: refused, no write, the ref untouched;
#   4. an annotated tag that peels elsewhere: refused, no write;
#   5. --dry-run: prints the two calls, writes nothing;
#   6. a tag that does not resolve: refused, no write;
#   7. a tag name that is not vMAJOR.MINOR.PATCH: usage error before any gh call.
#
# Local-only: tools/verify-local.sh runs it as the `annotate-tag` gate. Exit 0 = pass, 1 = fail.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK:?}"' EXIT

C=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa   # the release commit
D=dddddddddddddddddddddddddddddddddddddddd   # another commit
T=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb   # an existing tag object
N=eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee   # the tag object the fake POST creates

mkdir -p "$WORK/bin"
cat > "$WORK/bin/gh" <<'FAKE'
#!/usr/bin/env bash
# Fake `gh api`: the ref is $STATE/ref ("<type> <sha>"), tag object X is $STATE/obj-X
# ("commit <sha>"); every call is appended to $STATE/calls.
echo "$*" >> "$STATE/calls"
[ "${1-}" = api ] || exit 9
shift
method=GET
if [ "${1-}" = -X ]; then method="$2"; shift 2; fi
path="$1"; shift
field() { for a in "$@"; do case "$a" in "$KEY="*) printf '%s' "${a#"$KEY="}";; esac; done; }
case "$method $path" in
  "GET repos/o/r/git/ref/tags/"*)
    [ -f "$STATE/ref" ] || { echo '{"message":"Not Found"}' >&2; exit 1; }
    cat "$STATE/ref" ;;
  "GET repos/o/r/git/tags/"*)
    f="$STATE/obj-${path##*/}"; [ -f "$f" ] || exit 1; cat "$f" ;;
  "POST repos/o/r/git/tags")
    echo "commit $(KEY=object field "$@")" > "$STATE/obj-$NEW_OBJ"; echo "$NEW_OBJ" ;;
  "PATCH repos/o/r/git/refs/tags/"*)
    sha="$(KEY=sha field "$@")"; echo "tag $sha" > "$STATE/ref"; echo "$sha" ;;
  *) exit 9 ;;
esac
FAKE
chmod +x "$WORK/bin/gh"

FAILS=0
check() { # <ok?> <what>
  if [ "$1" -eq 0 ]; then echo "  ok   $2"; else echo "  FAIL $2"; FAILS=$((FAILS + 1)); fi
}
writes() { grep -c -E -- '-X (POST|PATCH)' "$STATE/calls"; }

# case <name> <expected exit> <initial ref or none> [script args...]
# SEED_T, when set, is what the existing tag object $T peels to ("commit <sha>").
case_run() {
  local name="$1" want="$2" ref="$3" rc
  shift 3
  STATE="$WORK/$name"
  mkdir -p "$STATE"
  : > "$STATE/calls"
  [ "$ref" = none ] || echo "$ref" > "$STATE/ref"
  [ -z "${SEED_T:-}" ] || echo "$SEED_T" > "$STATE/obj-$T"
  STATE="$STATE" NEW_OBJ="$N" PATH="$WORK/bin:$PATH" \
    bash "$ROOT/tools/annotate-tag.sh" --repo o/r --tag v1.2.3 "$@" > "$STATE/out" 2>&1
  rc=$?
  echo "$name"
  [ "$rc" -eq "$want" ]; check $? "exits $want (got $rc)"
}

case_run lightweight 0 "commit $C" --expect-sha "$C"
[ "$(writes)" -eq 2 ] && grep -q -- '-X POST repos/o/r/git/tags' "$STATE/calls" \
  && grep -q -- '-X PATCH repos/o/r/git/refs/tags/v1.2.3' "$STATE/calls"
check $? "one POST to git/tags, then one PATCH to the tag's ref"
grep -q -- "object=$C" "$STATE/calls" && grep -q -- "type=commit" "$STATE/calls"
check $? "the tag object points at the release commit"
[ "$(cat "$STATE/ref")" = "tag $N" ] && [ "$(cat "$STATE/obj-$N")" = "commit $C" ]
check $? "the ref names the new tag object, which peels to the same commit"

SEED_T="commit $C" case_run annotated 0 "tag $T" --expect-sha "$C"
[ "$(writes)" -eq 0 ] && [ "$(cat "$STATE/ref")" = "tag $T" ]
check $? "an annotated tag at the commit is left alone (no write)"

case_run moved 1 "commit $D" --expect-sha "$C"
[ "$(writes)" -eq 0 ] && [ "$(cat "$STATE/ref")" = "commit $D" ]
check $? "a tag that moved off the expected commit is refused, untouched"

SEED_T="commit $D" case_run annotated-elsewhere 1 "tag $T" --expect-sha "$C"
[ "$(writes)" -eq 0 ] && [ "$(cat "$STATE/ref")" = "tag $T" ]
check $? "an annotated tag that peels to another commit is refused (no write)"

case_run dry-run 0 "commit $C" --expect-sha "$C" --dry-run
[ "$(writes)" -eq 0 ] && grep -q "1. gh api -X POST repos/o/r/git/tags" "$STATE/out" \
  && grep -q "2. gh api -X PATCH repos/o/r/git/refs/tags/v1.2.3" "$STATE/out"
check $? "--dry-run prints the two calls and makes neither"

case_run absent 1 none --expect-sha "$C"
[ "$(writes)" -eq 0 ]
check $? "a tag that does not resolve is refused (no write)"

case_run bad-tag 2 "commit $C" --tag 'v1.2.3/../heads/main'
[ ! -s "$STATE/calls" ]
check $? "a tag name that is not vX.Y.Z is refused before any gh call"

if [ "$FAILS" -ne 0 ]; then
  echo "annotate-tag: FAIL — $FAILS check(s) failed"
  exit 1
fi
echo "annotate-tag: PASS"
