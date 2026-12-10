#!/usr/bin/env bash
# tools/annotate-tag.sh — turn a lightweight release tag into an annotated one, at the SAME commit
# (hub plan fleet-zero-2026-12, decision D-16).
#
# release-please cuts its tag through the Releases API, and the Releases API makes a LIGHTWEIGHT
# tag. The fleet's tags are annotated (hub .claude/rules/repo-hygiene.md, rule 9). This script
# fixes one tag through the git refs API, in two writes:
#
#   1. POST  repos/<repo>/git/tags              a tag object for <tag>, pointing at the commit
#   2. PATCH repos/<repo>/git/refs/tags/<tag>   the ref now names that tag object (force: true)
#
# The ref is UPDATED, never deleted and re-created, so the published Release never loses its
# tag. Then it re-reads the ref and proves it peels to the commit it named before: the tag's
# commit never changes (a tag whose peeled commit changes is a moved tag).
#
# Refuses, writing nothing, when the ref does not resolve, when it names something other than a
# commit or a tag object, or when --expect-sha is given and the tag does not peel to it (the
# tag moved off the release commit). A tag that is already annotated at the expected commit is
# a no-op, so a re-run is safe.
#
# Called by .github/workflows/release-please.yml for every tag release-please cuts, and usable
# by hand for an older tag (the plan's Phase 26 annotates v1.4.5 with it).
#
# Usage: tools/annotate-tag.sh --repo OWNER/NAME --tag vX.Y.Z [--expect-sha SHA]
#                              [--message TEXT] [--dry-run]
#   --dry-run  reads the ref (one GET) and prints the two write calls; it writes nothing.
# Needs `gh` authenticated with contents:write on the repository (GH_TOKEN in CI).
# Exit: 0 done (or already annotated, or a dry run) · 1 refused or failed · 2 usage.
# Tested by tools/test-annotate-tag.sh with a fake `gh` (verify-local's `annotate-tag` gate).

set -u

REPO="" TAG="" EXPECT="" MESSAGE="" DRY=0
usage() {
  echo "usage: tools/annotate-tag.sh --repo OWNER/NAME --tag vX.Y.Z [--expect-sha SHA]" \
       "[--message TEXT] [--dry-run]" >&2
  exit 2
}
while [ $# -gt 0 ]; do
  case "$1" in
    --repo)       REPO="${2-}"; shift 2 ;;
    --tag)        TAG="${2-}"; shift 2 ;;
    --expect-sha) EXPECT="${2-}"; shift 2 ;;
    --message)    MESSAGE="${2-}"; shift 2 ;;
    --dry-run)    DRY=1; shift ;;
    -h|--help)    usage ;;
    *) echo "annotate-tag: unknown argument: $1" >&2; usage ;;
  esac
done

# The tag and repo go into API paths: accept only their exact shapes, never a path fragment.
printf '%s' "$REPO" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' \
  || { echo "annotate-tag: --repo must be OWNER/NAME (got '$REPO')" >&2; exit 2; }
printf '%s' "$TAG" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' \
  || { echo "annotate-tag: --tag must be vMAJOR.MINOR.PATCH (got '$TAG')" >&2; exit 2; }
if [ -n "$EXPECT" ] && ! printf '%s' "$EXPECT" | grep -Eq '^[0-9a-f]{40}$'; then
  echo "annotate-tag: --expect-sha must be a full 40-hex commit sha (got '$EXPECT')" >&2; exit 2
fi
[ -n "$MESSAGE" ] || MESSAGE="Release $TAG"
command -v gh >/dev/null 2>&1 || { echo "annotate-tag: gh is not on PATH" >&2; exit 1; }

is_sha() { printf '%s' "$1" | grep -Eq '^[0-9a-f]{40}$'; }

# "<type> <sha>" of what refs/tags/$TAG names right now.
read_ref() { gh api "repos/$REPO/git/ref/tags/$TAG" --jq '.object.type + " " + .object.sha'; }
# "<type> <sha>" of what tag object $1 points at.
read_tag_object() { gh api "repos/$REPO/git/tags/$1" --jq '.object.type + " " + .object.sha'; }

if ! REF="$(read_ref)"; then
  echo "annotate-tag: refs/tags/$TAG does not resolve on $REPO; nothing written." >&2
  exit 1
fi
REF_TYPE="${REF%% *}" REF_SHA="${REF#* }"
is_sha "$REF_SHA" || { echo "annotate-tag: unreadable ref answer '$REF'" >&2; exit 1; }

if [ "$REF_TYPE" = "tag" ]; then
  if ! PEEL="$(read_tag_object "$REF_SHA")"; then
    echo "annotate-tag: tag object $REF_SHA does not read back; nothing written." >&2; exit 1
  fi
  PEEL_TYPE="${PEEL%% *}" PEEL_SHA="${PEEL#* }"
  if [ "$PEEL_TYPE" != "commit" ] || { [ -n "$EXPECT" ] && [ "$PEEL_SHA" != "$EXPECT" ]; }; then
    echo "annotate-tag: $TAG is annotated but peels to $PEEL_TYPE $PEEL_SHA, not commit" \
         "${EXPECT:-<any>}; nothing written." >&2
    exit 1
  fi
  echo "annotate-tag: $TAG is already annotated (tag object $REF_SHA) at commit $PEEL_SHA; nothing to do."
  exit 0
fi
if [ "$REF_TYPE" != "commit" ]; then
  echo "annotate-tag: refs/tags/$TAG names a $REF_TYPE ($REF_SHA), not a commit; nothing written." >&2
  exit 1
fi
COMMIT="$REF_SHA"
if [ -n "$EXPECT" ] && [ "$COMMIT" != "$EXPECT" ]; then
  echo "annotate-tag: $TAG points at $COMMIT, not the expected $EXPECT — the tag moved;" \
       "nothing written." >&2
  exit 1
fi

if [ "$DRY" -eq 1 ]; then
  echo "annotate-tag: DRY RUN — $TAG is lightweight at commit $COMMIT. The two calls it would make:"
  echo "  1. gh api -X POST repos/$REPO/git/tags -f tag=$TAG -f message='$MESSAGE' -f object=$COMMIT -f type=commit"
  echo "  2. gh api -X PATCH repos/$REPO/git/refs/tags/$TAG -f sha=<the tag object call 1 returns> -F force=true"
  echo "then re-read refs/tags/$TAG and prove it peels to commit $COMMIT. Nothing was written."
  exit 0
fi

if ! OBJ="$(gh api -X POST "repos/$REPO/git/tags" -f tag="$TAG" -f message="$MESSAGE" \
             -f object="$COMMIT" -f type=commit --jq '.sha')" || ! is_sha "$OBJ"; then
  echo "annotate-tag: creating the tag object failed; the ref is unchanged." >&2
  exit 1
fi
echo "annotate-tag: created tag object $OBJ for $TAG at $COMMIT"
if ! gh api -X PATCH "repos/$REPO/git/refs/tags/$TAG" -f sha="$OBJ" -F force=true \
       --jq '.object.sha' >/dev/null; then
  echo "annotate-tag: updating refs/tags/$TAG failed; it still names commit $COMMIT" \
       "(tag object $OBJ is unreferenced)." >&2
  exit 1
fi

# Prove it: the ref names the new tag object, and that object peels to the same commit.
AFTER="$(read_ref)" || AFTER="? ?"
PEEL="$(read_tag_object "$OBJ")" || PEEL="? ?"
if [ "$AFTER" != "tag $OBJ" ] || [ "$PEEL" != "commit $COMMIT" ]; then
  echo "annotate-tag: after the update refs/tags/$TAG reads '$AFTER' and $OBJ peels to '$PEEL';" \
       "expected 'tag $OBJ' -> 'commit $COMMIT'." >&2
  exit 1
fi
echo "annotate-tag: $TAG is annotated (tag object $OBJ); it peels to $COMMIT, unchanged."
