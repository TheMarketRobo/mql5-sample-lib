# SDK release pending

This file exists while the SDK's `#define TMKR_SDK_VERSION` is **ahead of the newest published
git tag** in `TheMarketRobo/sdk-mql5-lib`. It is the declared-debt half of site 6 in
`tools/gate-sdk-version-consistency.sh`, whose verdict on that site is three-way:

| Tag vs define | Verdict |
|---|---|
| tag **ahead** of define | hard fail — no waiver applies; a vendor downloading that release gets headers that disown it |
| tag **equal** to define | fully published — **this file must be deleted**, or the gate fails |
| tag **behind** define | allowed **only** while this file declares the exact pending tag below |

```
pending_sdk_tag: v1.6.1
```

The declared tag must be exactly `v` + the `#define`. The gate fails if it is anything else.

## Why the lag exists right now

SDK v1.6.1 is written, and its tag is not published yet. The define, its changelog entry and this
repo's version sites (the `CLAUDE.md` claim, `.release-please-manifest.json`) moved to `1.6.1`
together, because sites 1–3 move in lockstep and only site 6 has a waiver. The `v1.6.1` tag on
`sdk-mql5-lib` is published by hand once the change is on that repo's `main` and a MetaEditor
compile of the tree is clean for MQL5 and MQL4, the way v1.4.4 and v1.4.5 were released.

v1.6.1 changes licence texts and headers, and no statement of the SDK's code but the define: the
holder line says 2025, the file that adapts somebody else's names both of its licences, and the
README says when a compiled program owes that file's notice (counsel's answers L1, L2, L4 and L6,
hub decision record 0003). It includes v1.6.0, which sends a robot's deals and open positions in its
heartbeat while the server asks for them.

**`sdk-mql5-lib` has no `v1.5.0`, no `v1.5.1` and no `v1.6.0` tag either** (read 2026-12-24;
`v1.4.6` is the newest). They can stay without one: `v1.6.1` includes all three. Cutting them does not
repay this debt.

**To repay the debt:** publish `v1.6.1` on `sdk-mql5-lib` at the commit this repo's gitlink names,
then **delete this file in the same change** — once tag == define the gate fails while it is still
present.

## Sites 4–5 — the externally-owned assertions

The gate checks four of its six sites from this repo. Sites 4 and 5 live in the **private `aws/`
repo**, which this repo's CI does not check out, so they are named here rather than silently
skipped:

| Site | Where | What it asserts |
|---|---|---|
| 4 | `aws/src/endpoints/common/sdk-integrator/test/sdk-error-codes.test.ts` | the SDK's generated error catalog matches `catalog.json`, and `TMKR_SDK_VERSION` names the checkout's newest release tag — or a define ahead of it that this file declares pending, which it reads |
| 5 | `aws/.../sdk-integrator` `MIN_REQUIRED_SDK_VERSION` | the floor below which the integrator refuses to ship vendor output |

Neither moves for this release: v1.6.1 adds no error code and changes no payload's shape, so
`MIN_REQUIRED_SDK_VERSION` stays where it was.
