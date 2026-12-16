# Changelog

## [1.4.6](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.5.0...v1.4.6) (2026-12-16)


### Features

* **sdk:** advance the sdk to 1.5.0 and gate its version constant ([5791190](https://github.com/TheMarketRobo/mql5-sample-lib/commit/5791190a74f32c62d29eb7e023074ec7d1552e86))
* **sdk:** typed start-refusal reasons from the SDK ([#18](https://github.com/TheMarketRobo/mql5-sample-lib/issues/18)) ([180ce5f](https://github.com/TheMarketRobo/mql5-sample-lib/commit/180ce5f110c73328a4bbfd6e70d9fe11e6097c04))


### Bug Fixes

* blank committed key defaults, enforce TLS, gate SDK identity claims ([7e79eb1](https://github.com/TheMarketRobo/mql5-sample-lib/commit/7e79eb147167f38700274111025eb2d1586d3351))
* **ci:** install commitlint into the workspace so -x extends resolves ([2a338f4](https://github.com/TheMarketRobo/mql5-sample-lib/commit/2a338f46a4bd62911d9f898f0281032652103ac5))
* **sample-ea:** define TMKR_NO_WININET so the sample ships no DLL imports ([#22](https://github.com/TheMarketRobo/mql5-sample-lib/issues/22)) ([d0ee006](https://github.com/TheMarketRobo/mql5-sample-lib/commit/d0ee006495a129e17f3a35e796d8f0e4fa59ed6c))
* **sample-ea:** ship the v1.4.1 SampleTMRBot.ex5 built without DLL imports ([0f981a7](https://github.com/TheMarketRobo/mql5-sample-lib/commit/0f981a791766873ce6c7e89f0d062572ec9dd9f2))
* **sdk:** advance the SDK gitlink — credential redaction in debug logs ([6fd13c9](https://github.com/TheMarketRobo/mql5-sample-lib/commit/6fd13c96e8201b6b4462fb52323138cafd8dab68))
* **sdk:** advance the SDK gitlink — never read through a NULL JSON node on a 200 response ([#32](https://github.com/TheMarketRobo/mql5-sample-lib/issues/32)) ([def43c9](https://github.com/TheMarketRobo/mql5-sample-lib/commit/def43c97bba893053bc7fd4cba5b616f7d546a2a))
* **sdk:** advance the SDK gitlink — null-response guards and redacted error prints ([#30](https://github.com/TheMarketRobo/mql5-sample-lib/issues/30)) ([3a0acf5](https://github.com/TheMarketRobo/mql5-sample-lib/commit/3a0acf57709be0f5449fdc4ced74afe03a2a6e77))
* **sdk:** advance the SDK gitlink — NULL-safe reads of a malformed 200 reply ([#35](https://github.com/TheMarketRobo/mql5-sample-lib/issues/35)) ([5de6a0a](https://github.com/TheMarketRobo/mql5-sample-lib/commit/5de6a0a944840834e5583a18928e7cb576928c30))
* **sdk:** advance the SDK gitlink — the end-of-session contract ([#42](https://github.com/TheMarketRobo/mql5-sample-lib/issues/42)) ([26c51d1](https://github.com/TheMarketRobo/mql5-sample-lib/commit/26c51d183efd3986eb030fed10e0cb4875718974))


### Reverts

* **sdk:** hold the SDK gitlink at v1.4.3 (aab65c8), the tree MQL52026 vendors ([#34](https://github.com/TheMarketRobo/mql5-sample-lib/issues/34)) ([d2a44b5](https://github.com/TheMarketRobo/mql5-sample-lib/commit/d2a44b5a907da262e847209efe33ded93740d7a1))


### Continuous Integration

* **release:** annotate the tag each release cuts, at the same commit ([#46](https://github.com/TheMarketRobo/mql5-sample-lib/issues/46)) ([23adb0e](https://github.com/TheMarketRobo/mql5-sample-lib/commit/23adb0eb197ae139f00b94114622d9de97b2ac17))

## [1.5.0](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.6...v1.5.0) (2026-12-13)


### Features

* **sdk:** advance the SDK gitlink to 1.5.0 — the SDK sends its version (`sdk_version` on `/robot/start`, and the WinINet user agent), shows the server's shared-magic-number start warning as a user error, and defaults to `SDK_LOG_ERROR`
* **gate:** `tools/gate-sdk-version-consistency.sh` refuses a literal version string in the SDK's `Services/`

## [1.4.6](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.5...v1.4.6) (2026-12-13)


### Continuous Integration

* **release:** annotate the tag each release cuts, at the same commit ([#46](https://github.com/TheMarketRobo/mql5-sample-lib/issues/46)) ([23adb0e](https://github.com/TheMarketRobo/mql5-sample-lib/commit/23adb0eb197ae139f00b94114622d9de97b2ac17))

## [1.4.5](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.4...v1.4.5) (2026-12-04)


### Bug Fixes

* **sdk:** advance the SDK gitlink — the end-of-session contract ([#42](https://github.com/TheMarketRobo/mql5-sample-lib/issues/42)) ([26c51d1](https://github.com/TheMarketRobo/mql5-sample-lib/commit/26c51d183efd3986eb030fed10e0cb4875718974))

## [1.4.4](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.3...v1.4.4) (2026-10-13)


### Bug Fixes

* **sdk:** advance the SDK gitlink — never read through a NULL JSON node on a 200 response ([#32](https://github.com/TheMarketRobo/mql5-sample-lib/issues/32)) ([def43c9](https://github.com/TheMarketRobo/mql5-sample-lib/commit/def43c97bba893053bc7fd4cba5b616f7d546a2a))
* **sdk:** advance the SDK gitlink — NULL-safe reads of a malformed 200 reply ([#35](https://github.com/TheMarketRobo/mql5-sample-lib/issues/35)) ([5de6a0a](https://github.com/TheMarketRobo/mql5-sample-lib/commit/5de6a0a944840834e5583a18928e7cb576928c30))


### Reverts

* **sdk:** hold the SDK gitlink at v1.4.3 (aab65c8), the tree MQL52026 vendors ([#34](https://github.com/TheMarketRobo/mql5-sample-lib/issues/34)) ([d2a44b5](https://github.com/TheMarketRobo/mql5-sample-lib/commit/d2a44b5a907da262e847209efe33ded93740d7a1))

## [1.4.3](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.2...v1.4.3) (2026-10-07)


### Bug Fixes

* **sdk:** advance the SDK gitlink — null-response guards and redacted error prints ([#30](https://github.com/TheMarketRobo/mql5-sample-lib/issues/30)) ([3a0acf5](https://github.com/TheMarketRobo/mql5-sample-lib/commit/3a0acf57709be0f5449fdc4ced74afe03a2a6e77))

## [1.4.2](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.1...v1.4.2) (2026-10-05)


### Bug Fixes

* **sample-ea:** ship the v1.4.1 SampleTMRBot.ex5 built without DLL imports ([0f981a7](https://github.com/TheMarketRobo/mql5-sample-lib/commit/0f981a791766873ce6c7e89f0d062572ec9dd9f2))
* **sdk:** advance the SDK gitlink — credential redaction in debug logs ([6fd13c9](https://github.com/TheMarketRobo/mql5-sample-lib/commit/6fd13c96e8201b6b4462fb52323138cafd8dab68))

## [1.4.1](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.4.0...v1.4.1) (2026-09-17)


### Bug Fixes

* **sample-ea:** define TMKR_NO_WININET so the sample ships no DLL imports ([#22](https://github.com/TheMarketRobo/mql5-sample-lib/issues/22)) ([d0ee006](https://github.com/TheMarketRobo/mql5-sample-lib/commit/d0ee006495a129e17f3a35e796d8f0e4fa59ed6c))

## [1.4.0](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.3.3...v1.4.0) (2026-09-12)


### Features

* **sdk:** typed start-refusal reasons from the SDK ([#18](https://github.com/TheMarketRobo/mql5-sample-lib/issues/18)) ([180ce5f](https://github.com/TheMarketRobo/mql5-sample-lib/commit/180ce5f110c73328a4bbfd6e70d9fe11e6097c04))

## [1.3.3](https://github.com/TheMarketRobo/mql5-sample-lib/compare/v1.3.2...v1.3.3) (2026-09-11)


### Bug Fixes

* blank committed key defaults, enforce TLS, gate SDK identity claims ([7e79eb1](https://github.com/TheMarketRobo/mql5-sample-lib/commit/7e79eb147167f38700274111025eb2d1586d3351))
* **ci:** install commitlint into the workspace so -x extends resolves ([2a338f4](https://github.com/TheMarketRobo/mql5-sample-lib/commit/2a338f46a4bd62911d9f898f0281032652103ac5))
