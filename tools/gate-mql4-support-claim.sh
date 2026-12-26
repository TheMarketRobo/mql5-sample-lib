#!/usr/bin/env bash
# tools/gate-mql4-support-claim.sh — what the README says of a platform is what is verified
# (audit state-path SDK-12).
#
# ONE implementation, called by BOTH .github/workflows/ci.yml (job `mql4-support-claim`)
# and tools/verify-local.sh.
#
# What it defends. On a PUBLIC repo "Fully supported" is a claim that a vendor plans around, so
# it has to rest on something that runs: MetaEditor compiles both samples of that platform on
# every change of the compile service (MQL52026, compile-service/scripts/ci/compile_smoke.py).
#
# Two invariants, each in BOTH directions:
#   1. README says "Fully supported" for a platform  <=>  COMPILE_VERIFICATION.md
#      declares `<platform>_compile_verified: yes`.
#   2. COMPILE_VERIFICATION.md declares yes for a platform  <=>  the compile service's list
#      holds both samples of that platform. This half needs that repository beside this one,
#      as it is on a developer's machine in hub. CI does not check it out: there the gate
#      prints a NOTE and holds the first invariant alone.
#
# Both directions matter. A claim without a check behind it is the larger harm, but a doubt
# that stays in the README after the check exists keeps vendors from a platform that works.
#
# Portability: parsing is python3, never shell regex.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

for f in README.md COMPILE_VERIFICATION.md; do
  [ -f "$f" ] || { echo "ERROR: $f is missing — it is the state of record for this gate."; exit 1; }
done

python3 - <<'PY'
import os, re, sys

FULL = "Fully supported"
decl  = open("COMPILE_VERIFICATION.md", encoding="utf-8").read()
readme = open("README.md", encoding="utf-8").read()

fail = []

# --- the declaration ----------------------------------------------------------
declared = {}
for plat in ("mt5", "mt4"):
    m = re.search(rf"^{plat}_compile_verified:[ \t]*(yes|no)[ \t]*$", decl, re.M)
    if not m:
        fail.append(f"COMPILE_VERIFICATION.md has no '{plat}_compile_verified: yes|no' line.")
    else:
        declared[plat] = m.group(1) == "yes"
        print(f"  declared  {plat}_compile_verified: {m.group(1)}")

# --- the README Platform Support table ----------------------------------------
# Rows look like:  | MetaTrader 5 | Any | Fully supported |
rows = dict()
for m in re.finditer(r"^\|\s*MetaTrader\s*([45])\s*\|[^|]*\|\s*([^|]*?)\s*\|\s*$", readme, re.M):
    rows["mt" + m.group(1)] = m.group(2)

for plat in ("mt5", "mt4"):
    if plat not in rows:
        fail.append(f"README.md's Platform Support table has no MetaTrader {plat[-1]} row.")
        continue
    status = rows[plat]
    print(f"  README    MetaTrader {plat[-1]:<1} status: {status!r}")
    if plat not in declared:
        continue
    claims_full = status.strip().lower() == FULL.lower()
    if claims_full and not declared[plat]:
        fail.append(
            f"README.md claims MetaTrader {plat[-1]} is '{FULL}', but COMPILE_VERIFICATION.md "
            f"declares {plat}_compile_verified: no. Nothing compiles those samples, so the claim "
            "is unbacked on a PUBLIC repo. Either flip the declaration once a rail covers them, "
            "or keep the README honest."
        )
    if declared[plat] and not claims_full:
        fail.append(
            f"COMPILE_VERIFICATION.md declares {plat}_compile_verified: yes, but README.md still "
            f"hedges MetaTrader {plat[-1]} as {status!r}. A rail now covers it — say so. Update "
            "both in the same PR."
        )

# --- the evidence: which samples the compile service compiles ----------------------
SMOKE = "../MQL52026/compile-service/scripts/ci/compile_smoke.py"
SAMPLES = ("SampleTMRBot", "SampleTMRZigZag")
compared = os.path.isfile(SMOKE)
if compared:
    entries = re.findall(r'Compile\(\s*"[^"]*",\s*"(mt[45])",\s*"([^"]+)"', open(SMOKE, encoding="utf-8").read())
    if not entries:
        fail.append(f"{SMOKE} has no Compile(...) row this gate can read: its form has changed, so bring the gate up to it.")
    for plat, yes in declared.items() if entries else ():
        names = [f"{s}.mq{plat[-1]}" for s in SAMPLES]
        listed = [n for n in names if any(p == plat and e.endswith("/" + n) for p, e in entries)]
        print(f"  compiled  {plat}: {', '.join(listed) or 'none'}")
        if yes and listed != names:
            fail.append(
                f"COMPILE_VERIFICATION.md declares {plat}_compile_verified: yes, but the compile service's "
                f"list does not hold {' and '.join(n for n in names if n not in listed)}."
            )
        if not yes and listed == names:
            fail.append(
                f"COMPILE_VERIFICATION.md declares {plat}_compile_verified: no, but the compile service "
                f"compiles {' and '.join(names)} on every change. Say yes, and update README.md with it."
            )
else:
    print(f"  NOTE      {SMOKE} is not beside this repository: the declaration was not compared with it.")

if fail:
    print()
    for f in fail:
        print(f"ERROR: {f}")
    sys.exit(1)
print("\nREADME platform claims match the declared compile-verification state"
      + (", and that state matches what is compiled." if compared else "."))
PY
