# TheMarketRobo — MQL4/MQL5 Sample Library

This repository contains the complete developer kit and sample implementations for integrating MetaTrader 4 and MetaTrader 5 Expert Advisors and Custom Indicators with TheMarketRobo platform.

## Platform Support

| Platform | Minimum Version | Status |
|----------|----------------|--------|
| MetaTrader 5 | Any | Fully supported |
| MetaTrader 4 | Build 600+ | Supported, compile-verification pending |

The SDK uses a single codebase with conditional compilation (`#ifdef __MQL4__` / `#ifdef __MQL5__`) to support both platforms. The `TMR_Platform.mqh` compatibility header abstracts the few differences between platforms.

**What "compile-verification pending" means for MetaTrader 4.** The MQL4 support is built, not
faked — `TMR_Platform.mqh` carries real `#ifdef __MQL4__` compatibility code, and the `.mq4` samples
below are complete. What is missing is automation: the scheduled rail that compiles and attaches
this repo's samples currently covers the `.mq5` files only, so the `.mq4` ones are compiled by
nothing on every change. Treat MQL4 as supported-and-tested-by-hand rather than
continuously-verified, and expect to compile the `.mq4` samples yourself before relying on them.
The per-platform state of record is [`COMPILE_VERIFICATION.md`](COMPILE_VERIFICATION.md), which CI
checks against this table.

## Repository Structure

```text
mql5-sample-lib/
├── Experts/sample-ea/
│   ├── SampleTMRBot.mq5       # Sample EA (MetaTrader 5)
│   └── SampleTMRBot.mq4       # Sample EA (MetaTrader 4)
├── Indicators/sample-in/
│   ├── SampleTMRZigZag.mq5    # Sample Indicator (MetaTrader 5)
│   └── SampleTMRZigZag.mq4    # Sample Indicator (MetaTrader 4)
├── Include/
│   └── themarketrobo/         # TheMarketRobo SDK Submodule
├── LICENSE                    # Licence for every file here except the SDK
├── THIRD-PARTY.md             # What you need that someone else wrote
└── README.md
```

The folders match MetaTrader's data folder, so you can place the contents straight into it. The SDK
uses the standard library that ships with MetaTrader (`Object.mqh` and two files in `Arrays/`). Your
own installation already has it, and this repository holds no copy of it: see
[`THIRD-PARTY.md`](THIRD-PARTY.md).

## The SDK Submodule

The core logic that communicates with TheMarketRobo Platform lives in the `Include/themarketrobo` folder, which is maintained as a git submodule.

For comprehensive documentation on how the SDK works, its architecture, and the API endpoints it calls:
[**Read the SDK Documentation Here**](Include/themarketrobo/docs/README.md)

### Key Features
- **Cross-Platform:** Single SDK works on both MetaTrader 4 (build 600+) and MetaTrader 5.
- **Session Management:** Graceful start, heartbeat, and termination logic.
- **Config Sync (EAs only):** Real-time remote configuration delivery.
- **Symbol Allowlisting:** Dynamic remote control of allowed trading pairs.
- **Unified Base Class:** Clean object-oriented extension using `CTheMarketRobo_Base`.

## Sample Implementations

### 1. Sample Expert Advisor
- **MQL5:** `Experts/sample-ea/SampleTMRBot.mq5`
- **MQL4:** `Experts/sample-ea/SampleTMRBot.mq4`

The sample Expert Advisor demonstrates a fully-featured integration including:
- Defining an `IRobotConfig` to expose remotely configurable inputs (like Take Profit, Allow Trading).
- Inheriting from `CTheMarketRobo_Base`.
- Handling SDK callbacks like `on_config_changed` and `on_symbol_changed`.

The MQL4 and MQL5 EA samples share identical class code. The SDK's platform abstraction layer handles all differences internally.

### 2. Sample Custom Indicator
- **MQL5:** `Indicators/sample-in/SampleTMRZigZag.mq5`
- **MQL4:** `Indicators/sample-in/SampleTMRZigZag.mq4`

The sample Custom Indicator demonstrates a lighter integration path that:
- Uses the 1-argument indicator constructor to bypass config/magic_number requirements.
- Implements the `OnCalculate` event loop by overriding `on_calculate` in the SDK base class.
- Retains secure session registration and telemetry heartbeats.

The MQL4 version adapts the indicator buffer setup to use MQL4-style `SetIndexBuffer()` and `SetIndexStyle()` calls. The SDK class code and ZigZag logic remain identical.

## Quick Start

1. Clone this repository (with submodules): `git clone --recurse-submodules https://github.com/TheMarketRobo/mql5-sample-lib.git`
2. Place the contents logically within your MetaTrader data folder:
   - **MT5:** `MetaTrader 5/MQL5/` directory
   - **MT4:** `MetaTrader 4/MQL4/` directory
3. Ensure you have an active **API Key** from TheMarketRobo. **For local testing**, generate a new **test license** from your [Vendor Portal](https://vendor.themarketrobo.com) and use its API key with the production API (`https://api.themarketrobo.com`).
4. Compile the Sample EA or Indicator using MetaEditor.
5. Attach to a chart and input your API Key to initialize the secure session!

## Download without git

GitHub's **Download ZIP** button does not include git submodules, so the ZIP has an empty
`Include/themarketrobo/` folder and nothing compiles. The "Source code" downloads on a release page
are the same.

A release archive that holds the SDK is published with each SDK release. The first one is not out
yet: until it is, clone the repository with the command in [Quick Start](#quick-start).

If you already have a clone, it keeps working. To make it fetch the SDK over https too, pull and
then run `git submodule sync`.

## MQL4 Notes

- **Minimum build:** MQL4 build 600+ is required for OOP support (classes, virtual functions, inheritance).
- **Indicator self-removal:** MQL4 does not support programmatic indicator removal (`ChartIndicatorDelete` is MQL5-only). On MQL4, the SDK will stop the timer and alert the user to manually remove the indicator.
- **Symbol properties:** Some symbol metadata fields (country, sector, industry, etc.) are MQL5-only. These are gracefully omitted on MQL4.
- **OrderCalcMargin:** MQL4 has no equivalent of `OrderCalcMargin()`. Margin data will be reported as 0 (unavailable) on MQL4.

## Licence

Every file in this repository except the SDK is licensed under Apache-2.0 WITH LLVM-exception: see [`LICENSE`](LICENSE). The SDK, in `Include/themarketrobo/`, is a separate repository with its own licence. A product distributed through TheMarketRobo also follows the [Programmer Obligations](Include/themarketrobo/docs/PROGRAMMER_OBLIGATIONS.md), which the vendor accepted when joining.

The Market Robo name and logo are trademarks of TMKR Global, LLC. The licence does not let you use them as the name of your fork or product, or in a way that suggests we made or endorse it. You may say truthfully that your work uses or is based on the SDK.

The licence applies from the first release that carries the `LICENSE` file; earlier releases carry none. Which document governs what:

| Document | What it governs | Whom it binds |
|---|---|---|
| [`LICENSE`](LICENSE) | What anyone may do with the files in this repository, the SDK excepted | Everyone |
| [`THIRD-PARTY.md`](THIRD-PARTY.md) | What you need that someone else wrote, and where it comes from; it adds no terms | — |
| [`Include/themarketrobo/LICENSE`](Include/themarketrobo/LICENSE) | What anyone may do with the SDK, a separate repository with its own licence | Everyone |
| [`Include/themarketrobo/THIRD-PARTY-NOTICES.md`](Include/themarketrobo/THIRD-PARTY-NOTICES.md) | The upstream MIT notice for the one SDK file that adapts a third party's file | Anyone who redistributes that file, or a compiled program that contains it: every indicator that uses the SDK, and every Expert Advisor that does not define `TMKR_NO_WININET` |
| [`Include/themarketrobo/docs/PROGRAMMER_OBLIGATIONS.md`](Include/themarketrobo/docs/PROGRAMMER_OBLIGATIONS.md) | What a product distributed through TheMarketRobo must do | Vendors, who accepted it when joining |
