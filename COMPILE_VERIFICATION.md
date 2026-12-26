# Compile verification: what is checked on each platform

This file records, per MetaTrader platform, whether **MetaEditor compiles the samples in this
repository by itself, on every change**. It is the source of truth for the Platform Support table in
`README.md`, and CI (`.github/workflows/ci.yml`, job `mql4-support-claim`) fails if the two disagree.

The machine-readable lines are these two; do not reword them:

```
mt5_compile_verified: yes
mt4_compile_verified: yes
```

## What runs by itself

| Check | MetaTrader 5 | MetaTrader 4 |
|---|---|---|
| MetaEditor compiles the sample Expert Advisor and the sample indicator. An error or a warning fails the check | `SampleTMRBot.mq5`, `SampleTMRZigZag.mq5` | `SampleTMRBot.mq4`, `SampleTMRZigZag.mq4` |
| The SDK's headers run in a simulated terminal, through the life of a session | yes | yes |
| A compiled program runs on a live chart, and its journal is read | yes, with the sample indicator | **no** |

- **The compile** is made by TheMarketRobo's compile service, the one that also builds the products
  (`MQL52026`, `compile-service/scripts/ci/compile_smoke.py`). It compiles the four samples on every
  change of its own repository and again before each of its releases, with the SDK it builds products
  with. A check there compares its copies of the samples and of the SDK with this repository's.
- **The simulated terminal** is the SDK's own test, `Include/themarketrobo/tools/test-session-lifecycle.sh`.
- **MetaTrader 4 has no live check.** Both of its samples are compiled, and no automatic check puts a
  MetaTrader 4 program on a chart. So run your own product on a MetaTrader 4 demo account before you
  publish it.

## When this changes

`tools/gate-mql4-support-claim.sh` holds the lines above in both directions:

- `README.md` says "Fully supported" for a platform exactly when its line says `yes`;
- a line says `yes` exactly when the compile service's list holds both samples of that platform. This
  half runs where that repository is beside this one, not in CI.

So a sample that leaves the list, or a new one, changes the list, the line above and the row in
`README.md` together.

This file is about the samples as they are here. That a product of your own compiles, and that it
trades as you mean it to, is yours to test.
