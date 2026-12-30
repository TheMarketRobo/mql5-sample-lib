#!/usr/bin/env bash
# tools/verify-local.sh — LOCAL MIRROR of this repo's required CI checks
# (local-ci-fast-feedback P4).
#
# Why tools/ and not the fleet-standard scripts/: this repo is laid over a
# MetaTrader data folder, which has a `Scripts/` directory of its own, and dev
# machines are case-insensitive (core.ignorecase=true), so a lowercase scripts/
# would be that same directory. Do not "normalize" this path back.
#
# CI source of truth: .github/workflows/ci.yml (workflow "CI").
# The single ruleset-required context is its aggregator job:
#
#   required-checks -> needs: [sdk-version-consistency, sdk-tls-flags, secret-defaults,
#                              mql4-support-claim, commitlint, secret-scan]
#
# Mapping — one local gate per required job:
#
#   | CI job                  | Local gate                                                        |
#   |-------------------------|-------------------------------------------------------------------|
#   | sdk-version-consistency | tools/gate-sdk-version-consistency.sh — THE SAME SCRIPT ci.yml    |
#   |                         | runs. Four assertion sites: the TMKR_SDK_VERSION #define, the     |
#   |                         | CLAUDE.md claim, .release-please-manifest.json, and the newest    |
#   |                         | tag in the SDK submodule (three-way: ahead / equal / behind, the  |
#   |                         | last waived only by SDK_RELEASE_PENDING.md).                      |
#   |                         | Its first step is tools/gate-submodule-urls.sh (every submodule   |
#   |                         | address is https), also run here as the gate `submodule-urls`.    |
#   | sdk-tls-flags           | tools/gate-sdk-tls-flags.sh — same script.                        |
#   | secret-defaults         | tools/gate-secret-defaults.sh — same script — and then, as the    |
#   |                         | job's SECOND step, tools/gate-licence-files.sh (gap 17 B3):       |
#   |                         | LICENSE matches tools/licence.sha256 and equals the SDK's text;   |
#   |                         | every tracked file is ours (no stock MetaTrader file, nothing     |
#   |                         | compiled); the four sample sources carry the SPDX and holder      |
#   |                         | lines. No new required context: it is a step, not a job.          |
#   | mql4-support-claim      | tools/gate-mql4-support-claim.sh — same script. Here it also      |
#   |                         | reads the compile service's list in ../MQL52026, which CI does    |
#   |                         | not check out.                                                    |
#   | commitlint              | tools/commitlint-job.sh — THE SAME SCRIPT ci.yml runs, with the   |
#   |                         | one config tools/commitlint.config.cjs. CI judges the pull        |
#   |                         | request's title, or on a push the landed commit; never a range.   |
#   |                         | Here it reads HEAD's message, or the title you will open with:    |
#   |                         | PR_TITLE='fix(ci): …' bash tools/verify-local.sh.                 |
#   | secret-scan             | tools/gate-secret-scan.sh --submodules — the same script the      |
#   | (secret-scan.yml, the   | reusable workflow runs: gitleaks (default rules + .gitleaks.toml) |
#   |  reusable workflow      | over every file git would commit, this repo's and the SDK         |
#   |  ci.yml calls)          | submodule's, after a canary PEM block proves it can refuse a key. |
#   |                         | Uses the gitleaks on PATH; CI pins 8.30.1 by version and sha256.  |
#
# NOT MIRRORED — local-only, and labelled as such on purpose (ci-cd-hardening P13):
#
#   | gate 0             | the files copied from hub's masters are byte-identical to them.   |
#   |                    | Cheap, and it decides in under a second whether the expensive     |
#   |                    | gates below are even worth running.                               |
#   | ci-hygiene         | tools/test-ci-hygiene.sh: the Dependabot cooldown and prefix, the |
#   |                    | title-reading commitlint job, no range lint, no credential kept   |
#   |                    | after checkout, a time limit per job, the HTTPS tag fetch, one    |
#   |                    | commitlint config, and the pull request template. No CI job runs  |
#   |                    | it (hub plan delivery-gates-2026-12, Phase 21).                   |
#   | commit-msg-hook    | red-proves .githooks/commit-msg: a bad subject must be REFUSED    |
#   |                    | and a good one accepted. There is no CI job for this — the hook   |
#   |                    | IS the local tier, and a hook nobody proves is decoration.        |
#   | workflow-lint      | tools/lint-workflows.sh (actionlint + zizmor vs the committed     |
#   |                    | baseline). Deliberately NOT a CI job: installing zizmor on a      |
#   |                    | runner costs more billed minutes per PR than this repo's entire   |
#   |                    | gate matrix, and .claude/rules/local-verification.md already      |
#   |                    | makes running it on every workflow edit a standing local duty.    |
#   |                    | ⚠️ If it is ever promoted to a CI job it joins required-checks    |
#   |                    | `needs:` and this header in the SAME PR.                          |
#   | licence-redproof   | tools/test-gate-licence-files.sh: breaks LICENSE, THIRD-PARTY.md  |
#   |                    | and the sample headers one rule at a time in a scratch copy,      |
#   |                    | brings a stock file back in each way it could, and expects        |
#   |                    | tools/gate-licence-files.sh to go red each time, and green on the |
#   |                    | allowed exceptions. A gate nobody has seen fail is a claim, not a |
#   |                    | gate; CI runs only the gate, not its red-proof.                   |
#   | annotate-tag       | tools/test-annotate-tag.sh: tools/annotate-tag.sh (the step       |
#   |                    | release-please.yml runs to annotate the tag it cuts, D-16)        |
#   |                    | against a fake `gh`: two writes for a lightweight tag, none for   |
#   |                    | one that is annotated, moved, absent, or a --dry-run. No CI job   |
#   |                    | runs the release workflow on a PR, so this is its only test.      |
#   | release-archive    | tools/test-build-release-archive.sh: unpacks what                 |
#   |                    | tools/build-release-archive.sh writes, compares it with this      |
#   |                    | commit and the SDK commit its pointer names, and expects no       |
#   |                    | archive where the SDK is absent or a tag names another version.   |
#   | docs               | tools/test-docs.sh: what README.md, CLAUDE.md and the other       |
#   |                    | documents say of the SDK, the terminals, the archive and the aws  |
#   |                    | repository. The last part needs aws beside hub's other            |
#   |                    | repositories, so it is no CI job.                                 |
#
# Each required job's check is ONE implementation, called by both this mirror and
# ci.yml. That is deliberate: this file used to carry a hand-copy of the version
# check's sed/grep, and a hand-copy is what drifts. commitlint is the same script
# too; only the text it reads differs, because the title does not exist before the
# pull request does.
#
# One Δ no local mirror can close: CI reads the submodule at the sha the PR PINS and
# fetches its tags; your checkout may differ. The version gate says so when it does.
#
# NOT mirrored: .github/workflows/release-please.yml — push-to-main release
# automation, not a PR gate.
#
# MAINTENANCE CONTRACT: if ci.yml's required-checks `needs:` list changes, or a
# mirrored step's commands change, update this header and the gates below in the
# SAME PR.
#
# Encoding note: MetaTrader writes profiles, and many of its own sources, in
# UTF-16LE + CRLF. This script never modifies any file; the only MQL file it
# reads is the same UTF-8 CSDKConstants.mqh that ci.yml itself reads, with
# ci.yml's own sed mechanics. (secret-scan reads every file, but scans COPIES in
# a temporary directory, where it transcodes UTF-16 to UTF-8; the tree is untouched.)
#
# All gates run even when one fails; per-gate PASS/FAIL summary at the end;
# exit non-zero if any gate failed.

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

# shellcheck source=tools/lib/verify-local-gate0.sh
. "$ROOT/tools/lib/verify-local-gate0.sh"

# ---------------------------------------------------------------------------
# Gate 0 — the checks every repo's verify:local runs FIRST (ci-cd-hardening P2/P13).
#
# No lockfile check: this repo has no package manifest at all (tools/commitlint-job.sh
# installs commitlint into a throwaway dir by version, not from a lockfile). What it DOES
# have is files copied from hub's masters, and a copy that has been edited in place is
# drift that nothing else would ever notice — the repo's own CI stays green while its
# guard diverges from the other ten repos'.
# ---------------------------------------------------------------------------
gate_gate0() {
  local rc=0
  gate0_assert_template tools/lint-workflows.sh        ../scripts/templates/lint-workflows.sh || rc=1
  gate0_assert_template tools/commit-msg.sh            ../scripts/templates/commit-msg.sh     || rc=1
  gate0_assert_template tools/commitlint-job.sh        ../scripts/templates/commitlint-job.sh || rc=1
  gate0_assert_template tools/gate-secret-scan.sh      ../scripts/secret-scan.sh              || rc=1
  gate0_assert_template tools/skipped-by-name.py       ../scripts/skipped-by-name.py          || rc=1
  gate0_assert_template .github/pull_request_template.md \
    ../scripts/templates/pull_request_template.md || rc=1
  gate0_assert_template tools/lib/verify-local-gate0.sh ../scripts/lib/verify-local-gate0.sh  || rc=1
  return $rc
}

# ---------------------------------------------------------------------------
# commit-msg hook — RED-PROVED, not merely present (ledger L-13).
#
# "The file exists" is the claim every uninstalled hook in this fleet could also make.
# So this feeds the hook a message it MUST refuse and one it MUST accept, and fails if
# either verdict is wrong. It runs the hook exactly as git does: `commit-msg <file>`.
#
# Wiring is reported separately and does NOT fail: a fresh clone has not run
# `bash tools/install-hooks.sh` yet, and reporting that as a broken gate would train
# people to ignore this line.
# ---------------------------------------------------------------------------
gate_commit_msg_hook() {
  local hook="$ROOT/.githooks/commit-msg" tmp rc=0
  [ -f "$hook" ] || { echo "ERROR: $hook is missing."; return 1; }

  tmp="$(mktemp -d)" || return 1

  printf 'Bump thing from 1 to 2\n' > "$tmp/bad-subject"
  if bash "$hook" "$tmp/bad-subject" >/dev/null 2>&1; then
    echo "ERROR: the hook ACCEPTED a non-conventional subject ('Bump thing from 1 to 2')."
    echo "       That is the Dependabot default subject, which commitlint rejects — the"
    echo "       hook is not doing the one job it exists for."
    rc=1
  else
    echo "  refused a non-conventional subject                    ok"
  fi

  { printf 'fix: a legitimate subject\n\n'
    printf 'This body line is deliberately longer than one hundred columns so that the hook has something real to refuse.\n'
  } > "$tmp/long-body"
  if bash "$hook" "$tmp/long-body" >/dev/null 2>&1; then
    echo "ERROR: the hook ACCEPTED a body line over 100 columns — the rule whose failure"
    echo "       presents fleet-wide as 'CI was green and nothing shipped'."
    rc=1
  else
    echo "  refused a body line over 100 columns                  ok"
  fi

  printf 'fix(ci): a subject this repo should accept\n' > "$tmp/good"
  if bash "$hook" "$tmp/good" >/dev/null 2>&1; then
    echo "  accepted a well-formed conventional subject           ok"
  else
    echo "ERROR: the hook REFUSED a well-formed subject. A hook that refuses everything is"
    echo "       worse than none: the next commit is made with --no-verify and stays that way."
    bash "$hook" "$tmp/good"
    rc=1
  fi

  rm -rf "$tmp"

  local hp
  hp="$(git config core.hooksPath 2>/dev/null || true)"
  if [ "$hp" = ".githooks" ]; then
    echo "  wiring: core.hooksPath=.githooks                      installed"
  else
    echo "  wiring: NOTICE — core.hooksPath='${hp:-unset}' in THIS checkout, so git will not"
    echo "          run the hook here. The hook itself is proven above. Install with:"
    echo "          bash tools/install-hooks.sh"
  fi
  return $rc
}

# ---------------------------------------------------------------------------
# workflow-lint — actionlint + zizmor against the committed baseline. LOCAL-ONLY.
# ---------------------------------------------------------------------------
gate_workflow_lint() { bash "$ROOT/tools/lint-workflows.sh"; }
gate_ci_hygiene()    { bash "$ROOT/tools/test-ci-hygiene.sh"; }
gate_annotate_tag()  { bash "$ROOT/tools/test-annotate-tag.sh"; }
gate_release_archive() { bash "$ROOT/tools/test-build-release-archive.sh"; }
gate_docs()          { bash "$ROOT/tools/test-docs.sh"; }
# licence-redproof — the gate's own red-proof. LOCAL-ONLY (gap 17 B3).
gate_licence_redproof() { bash "$ROOT/tools/test-gate-licence-files.sh"; }

# ---------------------------------------------------------------------------
# Gates 1-4 — mirror of ci.yml jobs sdk-version-consistency, sdk-tls-flags,
# secret-defaults, mql4-support-claim. Each is THE SAME SCRIPT the workflow runs,
# so this mirror cannot drift from CI by transcription.
#
# The version gate additionally reports (report-only) when the local submodule
# checkout differs from the recorded gitlink, since CI tests the pinned sha.
# ---------------------------------------------------------------------------
gate_submodule_urls()          { bash "$ROOT/tools/gate-submodule-urls.sh"; }
gate_sdk_version_consistency() { bash "$ROOT/tools/gate-sdk-version-consistency.sh"; }
gate_sdk_tls_flags()           { bash "$ROOT/tools/gate-sdk-tls-flags.sh"; }
# secret-defaults is one CI job with two steps (gap 17 B3 added the second): both must pass.
gate_secret_defaults() {
  local rc=0
  bash "$ROOT/tools/gate-secret-defaults.sh" || rc=1
  bash "$ROOT/tools/gate-licence-files.sh"   || rc=1
  return $rc
}
gate_mql4_support_claim()      { bash "$ROOT/tools/gate-mql4-support-claim.sh"; }
gate_secret_scan()             { bash "$ROOT/tools/gate-secret-scan.sh" --submodules; }

# ---------------------------------------------------------------------------
# Gate 5 — mirror of ci.yml job: commitlint
# ---------------------------------------------------------------------------
gate_commitlint() {
  # nvm is not sourced in non-interactive shells (hub-wide trap) — extend PATH
  # with the pinned node before declaring npm missing.
  command -v npm >/dev/null 2>&1 || PATH="$HOME/.nvm/versions/node/v24.13.1/bin:$PATH"
  if ! command -v npm >/dev/null 2>&1; then
    echo "ERROR: npm not found on PATH (commitlint needs Node — CI uses Node 24)."
    return 1
  fi
  # CI judges the pull request's title, which does not exist before the pull request does,
  # so say which text this run judges.
  if [ -z "${PR_TITLE:-}" ]; then
    echo "commitlint: no PR_TITLE given, so this reads HEAD's message. CI reads the pull request's"
    echo "  title: PR_TITLE='fix(ci): …' bash tools/verify-local.sh judges the one you will open with."
  fi
  bash "$ROOT/tools/commitlint-job.sh"
}

# ---------------------------------------------------------------------------
# Runner — run ALL gates, summarize, exit non-zero on any failure
# ---------------------------------------------------------------------------
OVERALL=0
SUMMARY=""

run_gate() { # <display-name> <function>
  local name="$1" fn="$2" t0 rc dt verdict
  printf '\n=== gate: %s ===\n' "$name"
  t0=$SECONDS
  "$fn"
  rc=$?
  dt=$(( SECONDS - t0 ))
  # rc 3 is gate 0's NOTICE: the gate could not lint anything, which is neither a pass
  # nor a failure. Printing it as its own verdict is the point — a summary that says
  # PASS for a gate that examined nothing is the defect this whole file guards against.
  case "$rc" in
    0) verdict="PASS" ;;
    3) verdict="NOTE" ;;
    *) verdict="FAIL"; OVERALL=1 ;;
  esac
  SUMMARY="${SUMMARY}$(printf '  %-26s %-4s %3ss' "$name" "$verdict" "$dt")
"
}

run_gate "gate0"                   gate_gate0
run_gate "submodule-urls"          gate_submodule_urls
run_gate "sdk-version-consistency" gate_sdk_version_consistency
run_gate "sdk-tls-flags"           gate_sdk_tls_flags
run_gate "secret-defaults"         gate_secret_defaults
run_gate "mql4-support-claim"      gate_mql4_support_claim
run_gate "commitlint"              gate_commitlint
run_gate "secret-scan"             gate_secret_scan
run_gate "commit-msg-hook"         gate_commit_msg_hook
run_gate "workflow-lint"           gate_workflow_lint
run_gate "ci-hygiene"              gate_ci_hygiene
run_gate "licence-redproof"        gate_licence_redproof
run_gate "annotate-tag"            gate_annotate_tag
run_gate "release-archive"         gate_release_archive
run_gate "docs"                    gate_docs

printf '\n=== verify-local summary (required-checks mirror + local-only gates) ===\n%s' "$SUMMARY"
printf '  NOTE = the gate ran but had nothing to examine (never counted as a pass).\n'
if [ "$OVERALL" -ne 0 ]; then
  echo "RESULT: FAIL — at least one required gate did not pass."
  exit 1
fi
echo "RESULT: PASS — all required gates green."
exit 0
