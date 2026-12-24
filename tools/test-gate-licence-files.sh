#!/usr/bin/env bash
# tools/test-gate-licence-files.sh — RED-PROVES tools/gate-licence-files.sh.
# (gap 17 B3, plan gap-closure-7-ownership-and-developers, phase 7; the same idea as the
# SDK's script of the same name, from block B2.)
#
# A gate that has only ever been seen green is a gate nobody knows can fail
# (delivery-overhaul P1, "gates that could not fail"). This copies the working tree into a
# scratch git repo, breaks ONE thing per case, and demands that the gate goes red, naming
# the thing. Every file the gate requires is removed once; every rule it states is broken
# once; and the exceptions it allows (a stock file may say "All rights reserved"; a missing
# SDK checkout is a NOTE, not a pass) are checked too.
#
# `add -f`: a tracked file that .gitignore also matches is still tracked, and the generator
# counts it; the copy must keep it.
#
# The SDK pointer is a gitlink: the scratch repo gets the same gitlink entry (same sha) and
# a plain copy of the SDK's LICENSE under its path, which is all the gate reads there.
#
# LOCAL-ONLY: it is not a ci.yml job. CI runs the gate itself; this script is the proof
# that the gate can fail. If it is ever promoted to a job it joins required-checks
# `needs:` and tools/verify-local.sh's header in the SAME PR.
#
# It copies the tree about to be committed (tracked files plus untracked ones git would
# not ignore), so `git add` any new file first: THIRD-PARTY.md is generated from the index.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

GATE_REL="tools/gate-licence-files.sh"
SDK_DIR="Include/themarketrobo"

WORK="$(mktemp -d)" || exit 1
trap 'rm -rf "$WORK"' EXIT

BASE="$WORK/base"
mkdir -p "$BASE"
python3 -I - "$WORK/files.z" "$SDK_DIR" <<'PY' || { echo "ERROR: could not list the tree."; exit 1; }
import subprocess, sys
out, sdk = sys.argv[1], sys.argv[2].encode()
raw = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"])
files = [p for p in raw.split(b"\0") if p and p != sdk]
open(out, "wb").write(b"\0".join(files) + b"\0")
PY
tar -c --null -T "$WORK/files.z" -f - | tar -x -C "$BASE" || { echo "ERROR: could not copy the tree."; exit 1; }
if [ ! -f "$BASE/$GATE_REL" ]; then
  echo "FAIL: $GATE_REL does not exist (nothing to red-prove)."
  exit 1
fi

SDK_SHA="$(git ls-files -s -- "$SDK_DIR" | awk '{print $2}')"
[ -n "$SDK_SHA" ] || { echo "ERROR: $SDK_DIR is not a tracked gitlink."; exit 1; }
HAVE_SDK_LICENSE=0
if [ -f "$SDK_DIR/LICENSE" ]; then
  HAVE_SDK_LICENSE=1
fi
(
  cd "$BASE" || exit 1
  git -c core.hooksPath=/dev/null init -q . \
    && git -c core.hooksPath=/dev/null add -f -A >/dev/null 2>&1 \
    && git update-index --add --cacheinfo "160000,$SDK_SHA,$SDK_DIR" \
    || exit 1
  if [ "$HAVE_SDK_LICENSE" -eq 1 ]; then
    mkdir -p "$SDK_DIR" && cp "$ROOT/$SDK_DIR/LICENSE" "$SDK_DIR/LICENSE" || exit 1
  fi
) || { echo "ERROR: could not make the scratch repo."; exit 1; }

FAILS=0
CASES=0

# repin: re-pin LICENSE after a deliberate edit, so the case isolates the OTHER rule.
REPIN='python3 -I -c "import hashlib;open(\"tools/licence.sha256\",\"w\").write(hashlib.sha256(open(\"LICENSE\",\"rb\").read()).hexdigest()+\"  LICENSE\\n\")"'

# run_case <name> <expect: green|red> <needle-in-output|-> <mutation shell snippet, run in the copy>
run_case() {
  local name="$1" expect="$2" needle="$3" mutate="$4"
  local dir="$WORK/case-$CASES" out rc
  CASES=$((CASES + 1))
  cp -R "$BASE" "$dir" || { echo "ERROR: copy failed"; FAILS=$((FAILS + 1)); return; }
  ( cd "$dir" && eval "$mutate" && git -c core.hooksPath=/dev/null add -f -A >/dev/null 2>&1 ) \
    || { echo "FAIL  $name — the mutation itself failed"; FAILS=$((FAILS + 1)); return; }
  out="$(cd "$dir" && bash "$GATE_REL" 2>&1)"
  rc=$?
  if [ "$expect" = "green" ]; then
    if [ "$rc" -ne 0 ]; then
      printf 'FAIL    %s — expected the gate GREEN, it exited %s:\n%s\n' "$name" "$rc" "$out"
      FAILS=$((FAILS + 1))
    elif [ "$needle" != "-" ] && ! printf '%s' "$out" | grep -qF -- "$needle"; then
      printf 'FAIL    %s — green, but its output never says %q:\n%s\n' "$name" "$needle" "$out"
      FAILS=$((FAILS + 1))
    else
      printf '  ok    %s\n' "$name"
    fi
    return
  fi
  if [ "$rc" -eq 0 ]; then
    printf 'FAIL    %s — the gate stayed GREEN on a broken tree\n' "$name"
    FAILS=$((FAILS + 1))
  elif [ "$needle" != "-" ] && ! printf '%s' "$out" | grep -qF -- "$needle"; then
    printf 'FAIL    %s — red, but its message never says %q:\n%s\n' "$name" "$needle" "$out"
    FAILS=$((FAILS + 1))
  else
    printf '  ok    %s\n' "$name"
  fi
}

BOT="Experts/sample-ea/SampleTMRBot.mq5"
HOLDER_BOX="Copyright 2024, TMKR Global, LLC           |"
SPDX="// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception"

echo "--- the unbroken tree"
run_case "baseline is green"                              green -                       ':'

echo "--- every file the gate requires, removed once"
run_case "LICENSE removed"                                red "LICENSE"                 'rm LICENSE'
run_case "tools/licence.sha256 removed"                   red "licence.sha256"          'rm tools/licence.sha256'
run_case "THIRD-PARTY.md removed"                         red "THIRD-PARTY.md"          'rm THIRD-PARTY.md'
run_case "tools/gen-third-party.sh removed"               red "gen-third-party"         'rm tools/gen-third-party.sh'

echo "--- every rule, broken once"
run_case "LICENSE edited (sha256 differs from the pin)"   red "sha256"                  'printf " " >> LICENSE'
run_case "LICENSE re-pinned but not opening with its copyright line" red "must open with its copyright line" \
  "{ printf 'Scope\n\n'; cat LICENSE; } > l.tmp; mv l.tmp LICENSE; $REPIN"
run_case "LICENSE no longer names tools/"                 red "does not name our folder tools/" \
  "sed 's#in tools/,#in the tools folder,#' LICENSE > l.tmp; mv l.tmp LICENSE; $REPIN"
run_case "LICENSE names a stock folder"                   red "Include/Expert" \
  "printf '\nSee Include/Expert for details.\n' >> LICENSE; $REPIN"
run_case "LICENSE names a stock top-level folder"         red "Scripts" \
  "printf '\nSee Scripts/ for details.\n' >> LICENSE; $REPIN"
if [ "$HAVE_SDK_LICENSE" -eq 1 ]; then
  run_case "LICENSE text differs from the SDK's"          red "differs from the SDK's" \
    "sed 's/Version 2.0, January 2004/Version 2.0, January 2005/' LICENSE > l.tmp; mv l.tmp LICENSE; $REPIN"
  run_case "...and the SDK's text is what moved"          red "differs from the SDK's" \
    "sed 's/Version 2.0, January 2004/Version 2.0, January 2005/' $SDK_DIR/LICENSE > l.tmp; mv l.tmp $SDK_DIR/LICENSE"
else
  echo "  skip  the SDK-text cases: no $SDK_DIR/LICENSE in this checkout (initialise the submodule)"
fi
run_case "THIRD-PARTY.md edited by hand"                  red "THIRD-PARTY.md"          'printf "\nextra\n" >> THIRD-PARTY.md'
run_case "a stock file added, THIRD-PARTY.md not regenerated" red "differs from what the tree generates" \
  'mkdir -p Include/Math/Added && printf "// MetaQuotes\n" > Include/Math/Added/New.mqh'
run_case "a sample source lacks the SPDX line"            red "$BOT" \
  "grep -vF '$SPDX' $BOT > t.tmp; mv t.tmp $BOT"
run_case "a sample source's header names another holder"  red "Indicators/sample-in/SampleTMRZigZag.mq4" \
  "sed 's/$HOLDER_BOX/Copyright 2024, Somebody Else        |/' Indicators/sample-in/SampleTMRZigZag.mq4 > t.tmp; mv t.tmp Indicators/sample-in/SampleTMRZigZag.mq4"
run_case "a sample source's #property copyright names another holder" red "#property copyright" \
  "sed 's/^#property copyright .*/#property copyright \"Copyright 2024, The Market Robo Inc.\"/' Experts/sample-ea/SampleTMRBot.mq4 > t.tmp; mv t.tmp Experts/sample-ea/SampleTMRBot.mq4"
run_case "a fifth sample source without the SPDX line"    red "Indicators/sample-in/Extra.mq5" \
  'printf "// new\n" > Indicators/sample-in/Extra.mq5'
run_case "one of the four sample sources is gone"         red "is not tracked" \
  'rm Indicators/sample-in/SampleTMRZigZag.mq4'
run_case "a file of ours says All rights reserved"        red "README.md" \
  'printf "\nAll rights reserved.\n" >> README.md'
run_case "...in any case"                                 red "README.md" \
  'printf "\nALL RIGHTS RESERVED.\n" >> README.md'
run_case "a file of ours names the staging host"          red "README.md" \
  'printf "\nhttps://api.staging.themarketrobo.com\n" >> README.md'

echo "--- the allowed exceptions"
run_case "a stock file may say All rights reserved"       green - \
  'grep -q "All rights reserved" Scripts/Examples/OpenCL/Double/FFT.mq5'
if [ "$HAVE_SDK_LICENSE" -eq 1 ]; then
  run_case "a checkout without the SDK is a NOTE, not a pass or a failure" green "NOTE" \
    "rm $SDK_DIR/LICENSE"
fi

echo
if [ "$FAILS" -ne 0 ]; then
  echo "RESULT: FAIL — $FAILS of $CASES red-proof cases did not behave."
  exit 1
fi
echo "RESULT: PASS — $CASES red-proof cases behave."
exit 0
