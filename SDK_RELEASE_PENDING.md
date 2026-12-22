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
pending_sdk_tag: v1.5.0
```

The declared tag must be exactly `v` + the `#define`. The gate fails if it is anything else.

## Why the lag exists right now

SDK v1.5.0 is written but not yet released: the define, its changelog entry and this repo's
version sites (the `CLAUDE.md` claim, `.release-please-manifest.json`) moved to `1.5.0` together,
because sites 1–3 move in lockstep and only site 6 has a waiver. The `v1.5.0` tag on
`sdk-mql5-lib` is published by hand once the change is on that repo's `main` and a MetaEditor
compile of the tree is clean for MQL5 and MQL4, the way v1.4.4 and v1.4.5 were released.

v1.5.0 makes `TMKR_SDK_VERSION` the only place the version is written (the WinINet user agent and
`/robot/start`'s `sdk_version` read it), shows the server's `MAGIC_NUMBER_IN_USE` start warning as
a user error, and makes `SDK_LOG_ERROR` the default log level.

The same pointer also carries the licence (gap 17 B2 and B3): the SDK's own `LICENSE` and `THIRD-PARTY-NOTICES.md`, and this
repo's `LICENSE` and `THIRD-PARTY.md`. None of that moves the define. Publishing waits on the owner's sign-off on the licence
texts (hub errand E-5). This repo's own annotated `v1.5.0` tag was cut on 2026-12-20, before `LICENSE` existed, so it carries
none: the licence applies from the first release that does, and whether that is a later number is the release's decision.

**To repay the debt:** publish `v1.5.0` on `sdk-mql5-lib` at the commit this repo's gitlink names,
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

Neither moves for this release: v1.5.0 adds no error code, and it is additive on the wire, so
`MIN_REQUIRED_SDK_VERSION` stays where it was.
