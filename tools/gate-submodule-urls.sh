#!/usr/bin/env bash
# tools/gate-submodule-urls.sh — submodule_urls_are_https: every submodule address in
# .gitmodules starts with https://.
#
# A developer with no GitHub key clones this repository with
# `git clone --recurse-submodules` and gets the SDK with it. Any other form of address
# (git@host:path, ssh://, git://, http://, a relative path) needs a key, is not
# encrypted, or depends on how this repository was cloned.
#
# Called by tools/gate-sdk-version-consistency.sh, which the required CI job
# `sdk-version-consistency` runs, and by tools/verify-local.sh.
#
# git's own parser reads the addresses, so this gate cannot disagree with git about
# what an address is. The line number comes from a second, plain read of the file.
# A file that is missing, unreadable or names no address is a failure, not a pass.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

FILE=".gitmodules"
PATTERN='^submodule\..*\.url$'

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE is missing, so no submodule address could be checked."
  exit 1
fi

if ! git config --file "$FILE" --get-regexp "$PATTERN" >/dev/null; then
  echo "ERROR: no submodule address could be read from $FILE."
  exit 1
fi

checked=0
bad=0
# --null gives "key<newline>value<NUL>" for every address, so a value that holds spaces
# stays whole and a repeated key is read every time.
while IFS= read -r -d '' entry; do
  url="${entry#*$'\n'}"
  checked=$((checked + 1))
  case "$url" in
    https://*) ;;
    *)
      line="$(awk -v u="$url" 'tolower($0) ~ /url[ \t]*=/ && index($0, u) { print NR; exit }' "$FILE")"
      echo "ERROR: $FILE:${line:-?}: the address \"$url\" does not start with https://"
      bad=1
      ;;
  esac
done < <(git config --file "$FILE" --null --get-regexp "$PATTERN")

if [ "$bad" -ne 0 ]; then
  echo "       Write it as https://github.com/<owner>/<repository>.git"
  exit 1
fi

echo "submodule_urls_are_https: $checked submodule address(es) in $FILE, all https."
