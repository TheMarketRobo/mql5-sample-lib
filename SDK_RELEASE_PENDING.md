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
pending_sdk_tag: v1.7.0
```

The declared tag must be exactly `v` + the `#define`. The gate fails if it is anything else.

## Why the lag exists right now

SDK v1.7.0 is written, and its tag is not published yet. The define, its changelog entry and this
repo's version sites (the `CLAUDE.md` claim, `.release-please-manifest.json`) moved to `1.7.0`
together, because sites 1–3 move in lockstep and only site 6 has a waiver. The `v1.7.0` tag on
`sdk-mql5-lib` is published by hand once the change is on that repo's `main` and a MetaEditor
compile of the tree is clean for MQL5 and MQL4, the way v1.4.4 and v1.4.5 were released.

v1.7.0 keeps a product on its chart through a short loss of the connection, counts its times with
the terminal's tick counter, ties an indicator's session to one trading account, and gives the
headers' macros and functions names of the SDK's own. The whole list is above the define in
`Include/themarketrobo/Core/CSDKConstants.mqh`. `v1.6.1` is the newest tag (read 2026-12-26).

**To repay the debt:** publish `v1.7.0` on `sdk-mql5-lib` at the commit this repo's gitlink names,
then **delete this file in the same change** — once tag == define the gate fails while it is still
present.

## Sites 4–5 — the externally-owned assertions

The gate checks four of its six sites from this repo. Sites 4 and 5 live in the **private `aws/`
repo**, which this repo's CI does not check out, so they are named here rather than silently
skipped:

| Site | Where | What it asserts |
|---|---|---|
| 4 | `aws/src/endpoints/common/sdk-integrator/test/sdk-error-codes.test.ts` | the SDK's generated error catalog matches `catalog.json`, and `TMKR_SDK_VERSION` names the checkout's newest release tag — or a define ahead of it that this file declares pending, which it reads |
| 5 | `aws/.../sdk-integrator` `MIN_REQUIRED_SDK_VERSION` | the version that an integrated file names in the note at its top, for the vendor who compiles it |

Neither moves for this release: v1.7.0 adds no error code, and the integrator writes no code that
needs it, so `MIN_REQUIRED_SDK_VERSION` stays where it was.
