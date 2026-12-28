# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Infrastructure & connections

This repo is an **SDK/source library — nothing here is deployed.** The compiled EAs that consume it
call the platform backend at `https://api.themarketrobo.com` (licence checks, robot-download mint),
which is the **Hetzner box `main-prod`** (renamed from `hetzner-demo` 2026-07-13), not AWS. MQL5 source is compiled to `.ex5` by **MT-CVS**
(`mt-cvs.themarketrobo.xyz`, box `178.104.19.118`) — see `MQL52026/compile-service/`.

Full infrastructure inventory + connection guide: **`../docs/infrastructure-inventory.md`**.

## Platform map

This repo is described by the fleet's machine-checked platform map in hub:
[`../docs/platform-map/`](../docs/platform-map/) — 157 nodes · 151 edges · 6 views, half of it
**re-derived from these repos on every check** (compose services, cron and SQS-poller manifests,
systemd units, cloudflared hostnames, `.gitmodules`, self-hosted runner labels and every workflow
file).

**If you add, remove or rename anything it describes — a container, cron, poller, systemd unit,
tunnel hostname, Taskfile deploy verb, workflow, submodule, runner label, box, AWS lever, surface or
bridge — edit the map in the same commit**, then run `task platform-map:check` from hub root. The
derived half is read straight out of the repo, so an un-mirrored change is a **red gate**, not a
stale doc — and hub CI checks this repo at its **default-branch tip**, not at hub's gitlink, so the
gate can go red in hub because of a merge here.

Which YAML, which id convention, which file each fact is derived from:
[`../.claude/rules/platform-map.md`](../.claude/rules/platform-map.md) (path-scoped — it loads by
itself when you touch a compose file, a manifest, a workflow, a tunnel config, a systemd directory, a
Taskfile or `.gitmodules`). The narrative is
[`../.claude/skills/platform-architecture/references/platform-map.md`](../.claude/skills/platform-architecture/references/platform-map.md).

## graphify

**This repo has no knowledge graph** — it is small enough to read directly, so don't go looking for
`graphify-out/`. If a task genuinely needs one, `/graphify .` builds it (AST-only, no LLM cost) and
you must then add its stats here.

The MQL5 graph you probably want is in **`../MQL52026/`** (8,577 nodes, committed) — the framework,
Experts and Indicators live there. Query it from that repo root with `graphify explain "<Node>"` /
`graphify query "<question>" --budget 1200`; 🚫 never `Read` a `GRAPH_REPORT.md` or `graph.json`
whole, and don't invoke the `/graphify` skill just to ask a question (~12k tokens of SKILL.md — the
CLI alone answers reads). Full contract: `../.claude/rules/graphify.md`.

## Code intelligence — MCP servers

**`serena`** — LSP semantic navigation. Call `activate_project <this repo's path>` first, then
prefer its symbol tools over `grep` whenever you need *exact* references: grep finds strings,
serena finds bindings. **`semgrep`** — 5000+ deterministic rules for injection / authz / unsafe
patterns; scans locally, nothing uploaded. Reach for it **before** hand-auditing a diff
(`semgrep scan --config p/default <path>`). Contract + traps: `../.claude/rules/code-intelligence-mcp.md`.

No `codeatlas` instance is registered for this repo — use graphify for architecture questions.

## What This Repo Is

MQL4/MQL5 developer kit and sample implementations for integrating MetaTrader 4 (build 600+) and MetaTrader 5 Expert Advisors (EAs) and Custom Indicators with **TheMarketRobo** platform. The directory layout mirrors the standard MetaTrader `MQL5/` (or `MQL4/`) data folder structure — symlink or copy the repo into that data folder and compile in MetaEditor.

The core SDK lives in `Include/themarketrobo/` as a git submodule pointing at `TheMarketRobo/sdk-mql5-lib`. The SDK ships a single codebase that compiles for both platforms via `#ifdef __MQL4__` / `#ifdef __MQL5__` guards in `TMR_Platform.mqh`. Everything else in this repo is sample integration code, or this repo's own tools and documents. The standard library the SDK includes (`<Object.mqh>`, `<Arrays/…>`) ships with MetaTrader; this repo carried a copy of it up to 1.5.1 (see **Licence** below).

Current SDK version: **v1.7.1** (defined in `Include/themarketrobo/Core/CSDKConstants.mqh` as `TMKR_SDK_VERSION` — the changelog lives in the comment block above that define). v1.7.1 (2026-12-28) stores an indicator's session state safely. The session it keeps for its next load is in a sealed file that only its API key opens, that file and the kill file have new names, and an indicator takes over what a build with an older SDK left on its chart: a session that 1.7.0 saved goes on, and one that 1.6.1 or older saved, which names no trading account, is ended. Nothing changes for a robot, for vendor code or on the wire, and `MIN_REQUIRED_SDK_VERSION` is unchanged. MetaEditor compiled the four samples of this repo against it clean (0 errors, 0 warnings) on 2026-12-28. Its tag on `sdk-mql5-lib` is not published yet: `SDK_RELEASE_PENDING.md`. Earlier: v1.7.0 (2026-12-26) keeps a product on its chart through a short loss of the connection. A heartbeat that fails is sent again one interval later, and the product leaves when none has succeeded for three intervals (180 s at the default). A token refresh that gets no answer, or meets a fault of the server, is asked again every 30 s until 300 s after the token's end; one that is refused ends the session at once, with the server's reason in the journal (`TMKR-6002`). A start that finds every session of the licence in use waits up to 420 s for a free one. All of these times are counted with the terminal's tick counter, so summer time, a time zone or a clock that somebody sets changes none of them. An indicator's session belongs to one trading account, names arrive whole in any language, and the answer to a config change has typed values. Every macro of the headers, and every function but four, has a name of the SDK's own, so it cannot meet one of the product's; `Fire_*_Event()` still works, and `IsNonDestructiveDeinit()` is now `TMKRIsNonDestructiveDeinit()`. The SDK's documents are compared with its headers by its `tools/test-docs.sh`. Vendor code needs no change, but a product has to be compiled again to get any of this. `MIN_REQUIRED_SDK_VERSION` is unchanged (additive on the wire). The annotated `v1.7.0` tag is published on `sdk-mql5-lib`. Earlier: v1.6.1 (2026-12-24) changes licence texts and headers only, on counsel's answers L1, L2, L4 and L6 (hub record 0003): no statement of the SDK's code moved but the define. The holder line says 2025, `Services/CWinINetHttpService.mqh` names both of its licences in its SPDX line, and the README says when a compiled program owes that file's MIT notice. `MIN_REQUIRED_SDK_VERSION` is unchanged. Box #3 compiled the four samples of this repo against it clean (0 errors, 0 warnings) on 2026-12-24. The annotated `v1.6.1` tag is published on `sdk-mql5-lib`; it is the first SDK tag that carries `LICENSE`. Earlier: v1.6.0 (2026-12-21) sends a robot's trades when the server asks for them. While the answer to `/robot/start` or to a heartbeat says `"telemetry": { "deals": true }`, a robot's heartbeat carries `deals` (its own deals of this session, at most 50 a beat, each one again until the server's `acknowledged_ticket` reaches it) and `positions` (its open positions, at most 200). With the switch absent or false a heartbeat is v1.5.1's, byte for byte. A heartbeat the server refused is sent again as v1.5.1 does it: after a 409 whole, after any other failure without its trades, until an answer asks for them again. A comment, a manual trade, another robot's trade and any trade of a robot whose magic number is 0 are never sent. The SDK's `docs/api/robot-heartbeat-endpoint-flow.md` defines the fields. `MIN_REQUIRED_SDK_VERSION` is unchanged (additive on the wire). Box #3 compiled the four samples of this repo against it clean (0 errors, 0 warnings) on 2026-12-24. `sdk-mql5-lib` had no `v1.6.0` tag when v1.6.1 replaced it. Earlier: v1.5.1 (2026-12-24) keeps a heartbeat that the server refused with a 409 or a 5xx, or that never reached it, and sends it again with the config and symbol change results it carries; a 409 changes only its sequence number. The SDK used to delete it, so the server sent the change again and the robot applied it twice (sdk-mql5-lib #38). A session started before the terminal's first quote now gets its server start time at that quote, so `final_stats` counts its trades (sdk-mql5-lib #39). `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). Before release, box #3 compiled `SampleTMRBot` with the three changed headers in front of the v1.5.0 SDK: 0 errors and 0 warnings, for MQL5 and MQL4. `sdk-mql5-lib` had no `v1.5.1` tag when v1.6.0 replaced it. Earlier: v1.5.0 (2026-12-13) makes that define the only place the version is written: the WinINet user agent, which said `TheMarketRoboSDK/1.0` whatever the SDK was, now reads it, and `/robot/start` sends it as top-level `sdk_version` (never inside `static_fields`, whose schema takes no new keys); `tools/gate-sdk-version-consistency.sh` refuses a literal version string anywhere in the SDK's `Services/`. A started robot shows the server's `MAGIC_NUMBER_IN_USE` start warning — another live robot on the same trading account uses its magic number on a shared symbol — as a user error worded as advice; the session still starts, and an older server that sends no `warnings` changes nothing. Behaviour change: the SDK's default log level is `SDK_LOG_ERROR` (was `SDK_LOG_ALL`), so a product that never sets one no longer prints its request and response bodies into the customer's Experts log. `MIN_REQUIRED_SDK_VERSION` is unchanged (additive on the wire). Box #3 compiled that tree clean (0 errors, 0 warnings) for MQL5 and MQL4. `sdk-mql5-lib` had no `v1.5.0` tag when v1.5.1 replaced it (2026-12-24). Earlier: v1.4.6 (2026-12-13) judges a trade on its whole result: `robot-end`'s `final_stats` counts an MQL5 trade as won or lost on profit + swap + commission + `DEAL_FEE`, an exit taking its volume's share of the entry deals' commission and fee, so a trade the fee turned into a loss counts as lost, and `total_pnl` and `max_drawdown` include the fee (sdk-mql5-lib #30); MQL4 is unchanged. `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). The annotated `v1.4.6` tag is published on `sdk-mql5-lib`. Earlier: v1.4.5 (2026-12-04) added the end-of-session contract: `robot-end` sends `final_stats` computed from the session's closed trades and carries the shutdown detail in `final_stats.shutdown_reason` (sdk-mql5-lib #29); vendor code calling `terminate("<text>")` keeps working. Box #3 compiled the V7 SmokeTest clean (0 errors, 0 warnings) for MQL5 and MQL4 against this tree before release. `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). The annotated `v1.4.5` tag is published on `sdk-mql5-lib`. Earlier: v1.4.4 (2026-10-13) stops a malformed 200 reply from stopping the program: `start_session()`, `refresh_token()` and the heartbeat send in `Core/CSDKContext.mqh` read a 200 reply through JSON nodes that are NULL when its body does not parse (`CHttpService` leaves `json_body` NULL) or lacks a key (`operator[]` returns NULL), and MQL stopped the program with "invalid pointer access". `start_session()` now refuses a 200 without a jwt as a typed server error (`TMKR-9001`), `refresh_token()` reports it as a failed refresh and tests its payload allocations before `Add()` (sdk-mql5-lib #20), and the heartbeat confirms a 200 whose body does not parse and reads no instructions from it (sdk-mql5-lib #26). Behaviour change: a 200 with an empty jwt no longer starts a session; `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). Box #3 compiled the sample EA and indicator clean (0 errors, 0 warnings) for MQL5 and MQL4 against this tree before release. The annotated `v1.4.4` tag is published on `sdk-mql5-lib`. Earlier: v1.4.3 (2026-10-07) masked the server body in the SDK's four error-level failure messages — the start, end and refresh failures in `Core/CSessionManager.mqh` and the heartbeat failure in `Core/CSDKContext.mqh`, which are not debug-gated and so print in production builds that set `SDK_LOG_ERROR` — with the same `TmrRedactForLog()` the transport uses (sdk-mql5-lib #19), and stopped `end_session()` and `refresh_token()` reading a NULL response on their failure path: when `post()` returned NULL (an allocation failure) MQL stopped the program with "invalid pointer access"; both test the pointer first, as `start_session()` does, and report "No HTTP response" (sdk-mql5-lib #17). Only log text and that NULL path changed, and `MIN_REQUIRED_SDK_VERSION` was unchanged (additive). The annotated `v1.4.3` tag is published on `sdk-mql5-lib`. Earlier: v1.4.2 (2026-10-05) masked credentials in the HTTP transport's log prints: at `TMKR_LOG_ALL` — the level the SDK starts at until a product lowers it — `Services/CHttpService.mqh` printed every request's headers and body and every response body to the Experts log, so a kept log held the session JWT (after `Authorization: Bearer ` and in the `jwt`/`jwt_token` fields) and the product's `api_key` from the `/robot/start` body. Those prints, in both transports (`WebRequest` and WinINet), and the two `Error:` prints of a transport failure now go through `TmrRedactForLog()`: the bearer token prints as `Bearer ***` and the string value of `api_key`, `token`, `session_token`, `access_token`, `refresh_token`, `jwt` and `jwt_token` as `***`. Only log text changed; the error-level prints of a server refusal body in `Core/CSessionManager.mqh` and `Core/CSDKContext.mqh` stayed unmasked until v1.4.3. The annotated `v1.4.2` tag is published on `sdk-mql5-lib`, and `MIN_REQUIRED_SDK_VERSION` was unchanged (additive). Earlier: v1.4.1 (2026-09-17) lets an EA ship **no DLL imports at all**: an EA never *calls* `wininet.dll` or `kernel32.dll` (it uses `WebRequest()`), but `Services/CHttpService.mqh` included `CWinINetHttpService.mqh` unconditionally and MetaEditor records an import-table entry for every imported DLL whether or not the code runs — so every SDK-integrated EA shipped as a product the terminal reports as requiring DLL imports, and a customer running with "Allow DLL imports" off saw a warning on a robot that needs none. Defining `TMKR_NO_WININET` before the SDK include now compiles out the include, the `post_wininet()` declaration and its body, so neither `#import` block reaches the binary; both dialects of `Experts/sample-ea/SampleTMRBot` define it. 🚫 Indicators must **not** — `WebRequest()` returns 4014 from indicator context, so WinINet is their only transport, and `CWinINetHttpService.mqh` `#error`s if it is reached with the macro defined (an indicator that somehow reaches `post()` is refused with `TMKR-3011` naming the macro). No behaviour change when the macro is undefined, which is every pre-1.4.1 build; the annotated `v1.4.1` tag is published on `sdk-mql5-lib` and equals the define, and `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). Up to 1.5.1 this repo carried a compiled `SampleTMRBot.ex5`, the v1.4.1 build (2026-09-20, compiled by MetaEditor on box #3 through `compile-service/scripts/compile_client.py` against the vendored SDK at MQL52026 `d59e9a13`; 184,414 B, sha256 `897d675a…` — the same source with `TMKR_NO_WININET` stripped compiles to 195,920 B). ⚠️ `strings` on an `.ex5` cannot prove the import table is gone (EX5 bodies are encrypted bytecode: the pre-1.4.1 binary that certainly imported both DLLs also shows 0 hits) — the proof is attaching it with "Allow DLL imports" OFF and reading the journal's init line (mql-todos-drain P10, human step 7). Earlier: v1.4.0 (2026-09-12) makes a refused session start say **why**: the SDK reads the RFC 7807 problem `POST /robot/start` returns and alerts a typed reason — `ENUM_TMKR_START_REFUSAL`: license expired, API key not recognized, maximum sessions, rate limited, … — instead of reporting every refusal as `TMKR-3020` "could not connect"; vendor code can read it after `on_init()` with `get_start_refusal()` / `get_start_refusal_code()` (decision D-02). The key refusal stays one reason on purpose: the server answers a mistyped, deleted or rotated key identically. The annotated `v1.4.0` tag is published on `sdk-mql5-lib`, and `MIN_REQUIRED_SDK_VERSION` is unchanged (additive). Earlier: v1.3.3 (2026-09-12) was a **version-identity bump only — no SDK source change** — carried by this repo's first public release (its version and the SDK `#define` move in lockstep, sites 1 and 3 of `tools/gate-sdk-version-consistency.sh`); its SDK tag was never published, and `SDK_RELEASE_PENDING.md` declared that lag until v1.4.0 repaid it. Earlier: v1.3.2 (2026-08-25) restored TLS certificate validation on the indicator transport: `CWinINetHttpService` had built its WinINet flags with `INTERNET_FLAG_IGNORE_CERT_CN_INVALID | _DATE_INVALID` set **unconditionally**, so every request it made — each carrying the vendor API key and the session token — accepted any CA-issued certificate for any hostname, expired or not. Both flags now compile in only under an opt-in `TMKR_INSECURE_TLS_DEBUG` macro that is defined nowhere in the shipped tree (CI job `sdk-tls-flags` fails if they go unconditional again). The EA transport (`CHttpService`/`WebRequest`) was never affected. Earlier: v1.3.1 (2026-07-19) fixed the token-refresh self-DoS: the effective refresh threshold is now clamped to half the token's real lifetime and failed refreshes retry on a 30 s cooldown — previously a threshold ≥ the token lifetime (emitted robots set 300 s against 300 s tokens) produced ~1 `POST /robot/refresh` per second. Earlier: v1.3.0 added the synchronous `ITMKR_SymbolGate` seam; v1.2.1 (2026-07-09) restored the pre-TMKR-rename backwards-compat aliases in `Include/themarketrobo/TMKR_Compat.mqh` — the 2026 rename had shipped without them, which made every legacy-name consumer (these samples included) uncompilable. `MIN_REQUIRED_SDK_VERSION` is a note to the vendor: the [SDK Integrator Lambda](#sdk-integrator-pipeline) writes it at the top of every file it integrates ("Requires TheMarketRobo SDK v1.1.1 or later"), because the vendor compiles that file against the SDK on their own machine.

**Licence (gap 17 B3, and counsel's answer L3).** `LICENSE` (Apache-2.0 WITH LLVM-exception, holder
`Copyright 2025, TMKR Global, LLC`) covers every file here except the SDK in `Include/themarketrobo/`, a separate repository
with its own `LICENSE` and `THIRD-PARTY-NOTICES.md`. Up to 1.5.1 this repo also held 687 of MetaQuotes' files (standard
library, examples, profiles, compiled programs), which no licence lets us publish: 1.6.1 removed them, and both ZigZag samples
were written again from scratch. 🚫 Never add a file you did not write, and never run `git add -A` in a clone that sits inside a
MetaTrader data folder: MetaTrader puts those same files beside ours, and `tools/gate-licence-files.sh` goes red on each one.
`LICENSE` is pinned by `tools/licence.sha256`: a changed text needs a re-pin in the same commit and the owner's sign-off on the
text first (hub errand E-5). The four sample sources carry `// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception` and the
holder line. This repo's own `v1.5.0` tag predates `LICENSE`, so it carries none; `v1.5.1` carries it with the old scope, beside
the stock files; `v1.6.1` is the first release that holds our files only, and only source: compile a sample yourself.

## Architecture

### SDK Integration Pattern

All integrations extend `CTheMarketRobo_Base` from `<themarketrobo/TheMarketRobo_SDK.mqh>` (single include). The underlying class is now named `CTMKR_RobotBase` after the 2026 TMKR-namespace rename; both names refer to the same type and `IRobotConfig` / `CTheMarketRobo_Bot_Base` are kept as backwards-compatibility aliases so existing vendor code compiles unchanged.

**Robot (Expert Advisor):**
- Constructor: `CTheMarketRobo_Base(uuid, new YourConfig())` — 2-arg, takes a version UUID + `IRobotConfig` implementation
- Init: `on_init(api_key, magic_number)` — registers session via `POST /robot/start`
- Override: `on_tick()`, `on_config_changed(event_json)`, `on_symbol_changed(event_json)`
- Config schema is defined by subclassing `IRobotConfig` with `define_schema()`, `apply_defaults()`, `to_json()`, `update_from_json()`, `update_field()`, `get_field_as_string()`

**Indicator:**
- Constructor: `CTheMarketRobo_Base(uuid)` — 1-arg, no config/magic number
- Init: `on_init(api_key)` — lighter session registration
- Override: `on_calculate(...)` with full MQL5 `OnCalculate` signature
- Indicator buffers must be global (MQL requirement); class handles logic only
- SDK can be compile-time disabled with `#define TMR_SDK_DISABLED` before the SDK include — produces a no-op stub with zero network code or DLL references in the compiled binary

### Cross-Platform (MQL4/MQL5)

`TMR_Platform.mqh` handles all platform differences via `#ifdef __MQL4__` / `#ifdef __MQL5__`:
- **Sentinel values** for MQL5-only enum constants (e.g., `ACCOUNT_MARGIN_MODE`, `SYMBOL_COUNTRY`, `TERMINAL_X64`) — set to `-1` on MQL4, checked with `TMR_IsXPropertyAvailable()`
- **Order type aliases**: `ORDER_TYPE_BUY`/`ORDER_TYPE_SELL` mapped to MQL4's `OP_BUY`/`OP_SELL`
- **Wrapper functions** for APIs whose signatures or availability differ: `TMR_OrderCalcMargin()`, `TMR_ChartIndicatorDelete/Total/Name()`, `TMR_ChartWindowFind()`, `TMR_ChartGetInteger()`, `TMR_MQLInfoString()`, `TMR_MQLInfoInteger()`
- **Platform identifier**: `TMR_PLATFORM` constant (`"mt4"` or `"mt5"`) — sent to backend in session start payload

**MQL4 limitations** (gracefully handled by the SDK):
- `ChartIndicatorDelete()` exists in MQL4 but is restricted to EAs/scripts only — the SDK uses 3-layer secure termination: `ChartIndicatorDelete` (works for self-deletion on many MT4 builds), then functional death (hides all draws, blocks calculation), then a persistent kill file (blocks restart on timeframe change)
- No `OrderCalcMargin()` — margin data reported as 0
- Some `SYMBOL_*` string properties and `ACCOUNT_*` properties are MQL5-only — omitted from payloads on MQL4. Most `TERMINAL_*` properties exist on both platforms (only `TERMINAL_X64` is MQL5-exclusive)
- Indicator buffer setup uses MQL4 syntax: `SetIndexBuffer(idx, buf)` + `SetIndexStyle()` instead of 3-arg `SetIndexBuffer`

### Strategy Tester Bypass (v1.1.0+)

The SDK auto-detects MT4/MT5 Strategy Tester runs and short-circuits the entire session lifecycle — no API key required, no `WebRequest()` calls, no heartbeats. The vendor's `on_tick()` / `on_calculate()` body runs normally; only the SDK plumbing is bypassed.

Detection lives in `TMR_Platform.mqh` and is layered for resilience:

- **Layer 1 (cross-platform):** `MQLInfoInteger(MQL_TESTER / MQL_OPTIMIZATION / MQL_VISUAL_MODE)` — works on MQL4 build 600+ and MQL5.
- **Layer 2 (MT5-only, `#ifdef __MQL5__`):** `MQLInfoInteger(MQL_FRAME_MODE / MQL_FORWARD)` — catches frame mode and forward-testing.
- **Layer 3 (MT4-only, `#ifdef __MQL4__`):** Legacy `IsTesting()` / `IsOptimization()` / `IsVisualMode()`. These MUST stay under `__MQL4__` — MetaEditor 5 rejects them as `undeclared identifier` and there is no compat shim. v1.1.0 shipped Layer 3 unconditionally, which broke MQL5 builds for vendors; v1.1.1 fixed the guard.

Public API:
- `TMR_IsInTester()` — true in any tester run (testing, optimization, visual, frame mode, forward)
- `TMR_IsInOptimization()`, `TMR_IsInVisualMode()`
- `TMR_TesterDetectionTrace()` — returns the name of the signal that fired (`"MQL_TESTER"` etc.) or `"none"`
- `TMR_GetTesterModeLabel()` — returns `"live"`, `"tester"`, `"tester:optimization"`, or `"tester:visual"`

The integrator also rewrites empty-API-key gates so backtests don't abort: an `if(InpApiKey == "") return INIT_FAILED;` becomes `if(InpApiKey == "" && !TMR_IsInTester()) return INIT_FAILED;`.

### MQL4/MQL5 Lifecycle Wiring (both types)

Every MQL4/MQL5 event handler must delegate to the SDK instance (event names are identical on both platforms since MQL4 build 600+):
- `OnInit()` → `instance.on_init(...)`
- `OnDeinit(reason)` → `instance.on_deinit(reason)`
- `OnTimer()` → `instance.on_timer()` (drives heartbeats)
- `OnChartEvent(...)` → `instance.on_chart_event(...)` (the SDK's own events: config changes, symbol changes, and a termination that the server asks for)
- `OnTick()` → `instance.on_tick()` (robots only)
- `OnCalculate(...)` → `instance.on_calculate(...)` (indicators only)

Always guard calls with `CheckPointer(instance) != POINTER_INVALID`. For vendors who want to collapse the boilerplate, `Include/themarketrobo/TMR_AutoWire.mqh` provides macros (`TMR_DECLARE_ROBOT`, `TMR_DECLARE_INDICATOR`, `TMR_FORWARD_*`).

### Config Schema System (Robots)

`IRobotConfig` subclasses define a typed schema using a builder API:
- Field types: `create_integer`, `create_decimal`, `create_boolean`, `create_radio`, `create_multiple`
- Chained methods: `.with_range()`, `.with_step()`, `.with_precision()`, `.with_option()`, `.with_group()`, `.with_depends_on()`, `.with_description()`, `.with_tooltip()`, `.with_selection_limits()`, `.with_default_selections()`
- Dependencies use `CConfigDependency` with `.set_string_value()` or `.set_bool_value()` for conditional field visibility

### Deferred Self-Removal (Indicators)

When indicator init fails, MQL5 won't fire `OnTimer` / `OnCalculate` if `OnInit` returns failure. The pattern is: return `INIT_SUCCEEDED` anyway, set `g_pending_removal = true`, and call `SDKRemoveIndicatorFromChart(short_name)` on the next timer/calculate tick. If removal fails (common on MQL4), the SDK applies functional death (hides all draws, blocks `OnCalculate`) and writes a persistent kill file that blocks restart on timeframe change. `SDKRemoveIndicatorFromChart` is the legacy name; the post-rename canonical name is `TMKRRemoveIndicatorFromChart` — both work.

## SDK Integrator Pipeline

Vendors don't hand-edit their EAs to add the SDK boilerplate — they upload source through the Vendor Portal and a backend Lambda integrates the SDK automatically. The Lambda lives at `aws/src/endpoints/common/sdk-integrator/` in the sibling `aws/` repo. Relevant cross-cuts:

- The Lambda emits a `-sdk-integrated.{mq4,mq5}` file that `#include`s `<themarketrobo/TheMarketRobo_SDK.mqh>` — vendors compile that file in MetaEditor against THIS repo's `Include/themarketrobo/` headers.
- The Lambda's `validator.ts` runs structural checks on the integrated output. Check #17 (added 2026-05-17) scans for unguarded MQL4-only `IsTesting()` / `IsOptimization()` / `IsVisualMode()` calls — hard error on MQL5 target.
- Symbol rename: SDK class/enum/macro names use the `TMKR_*` namespace post-2026 rename (see `aws/src/endpoints/common/sdk-integrator/src/lib/sdk-symbols.ts` for the authoritative map). Legacy names like `CTheMarketRobo_Base`, `IRobotConfig`, `CJAVal`, `SDKSetLogLevel`, `SDK_LOG_ERROR`, `ENUM_SDK_LOG_LEVEL` remain valid through backward-compat aliases.
- Regression tests for SDK source structure live at `aws/src/endpoints/common/sdk-integrator/test/sdk-headers-platform-guards.test.ts` — these tests **read this repo's `Include/themarketrobo/` files** to assert SDK invariants (enum casts present, `IsTesting()` only inside `#ifdef __MQL4__`, no unprefixed `c0..c9` locals, etc.). If you change SDK headers, run those tests:
  ```bash
  cd ../aws/src/endpoints/common/sdk-integrator && npm test -- --testPathPatterns=sdk-headers-platform-guards
  ```

## Key Files

| Path | Role |
|------|------|
| `Experts/sample-ea/SampleTMRBot.mq5` | Reference EA (MQL5) — full SDK integration with 19-field config schema |
| `Experts/sample-ea/SampleTMRBot.mq4` | Reference EA (MQL4) — identical class code, `.mq4` extension |
| `Indicators/sample-in/SampleTMRZigZag.mq5` | Reference indicator (MQL5) — ZigZag + SDK session/heartbeat |
| `Indicators/sample-in/SampleTMRZigZag.mq4` | Reference indicator (MQL4) — adapted buffer setup for MQL4 |
| `Include/themarketrobo/` | SDK submodule (do not edit here; changes go to `TheMarketRobo/sdk-mql5-lib`) |
| `Include/themarketrobo/TheMarketRobo_SDK.mqh` | Single public include — pulls in everything |
| `Include/themarketrobo/TMR_Platform.mqh` | MQL4/MQL5 compatibility layer — platform detection, wrappers, sentinel values, `TMR_IsInTester()` family |
| `Include/themarketrobo/TMR_AutoWire.mqh` | Boilerplate-elimination macros for event handler wiring |
| `Include/themarketrobo/Core/CSDKConstants.mqh` | `TMKR_SDK_VERSION` + `TMR_SDK_DISABLED` toggle + backend URL constants |
| `LICENSE` · `tools/licence.sha256` | The licence for every file here but the SDK (its scope paragraph says so), then the SDK's text; pinned by hash |
| `THIRD-PARTY.md` · `tools/gate-licence-files.sh` | What a developer needs that someone else wrote, and the gate that keeps everybody else's files out of this repo |
| `tools/build-release-archive.sh` | Writes `mql5-sample-lib-with-sdk-<version>.zip`: the committed samples with the SDK in its place, for a developer without git. It publishes nothing |
| `COMPILE_VERIFICATION.md` | Which samples are compiled and run by themselves, per platform. The README's support table rests on it |

## Development

### Setup
```bash
git clone --recurse-submodules <repo_url>
# or if already cloned:
git submodule update --init --recursive
```
Place or symlink repo contents into your MetaTrader 5 `MQL5/` (or MetaTrader 4 `MQL4/`) data folder, then compile the desired `.mq4`/`.mq5` in MetaEditor (F7).

### Testing
- **Local connectivity testing** requires a test license from the [Vendor Portal](https://vendor.themarketrobo.com) — use its API key with the production API (`https://api.themarketrobo.com`); staging has been decommissioned
- **Strategy Tester** runs work without an API key — the SDK auto-detects tester mode and runs offline (`docs/STRATEGY_TESTER_GUIDE.md` in the SDK submodule documents the bypass)
- There is no CLI build for `.mqh` files — MetaEditor is the only compiler. SDK structural regressions are caught by the Jest tests in the sibling `aws/` repo (see [SDK Integrator Pipeline](#sdk-integrator-pipeline))
- What the SDK sends, and when, is tested without MetaEditor: `bash Include/themarketrobo/tools/test-session-lifecycle.sh` takes a robot and an indicator through the life of a session, and `bash Include/themarketrobo/tools/test-deal-reporting.sh` reads what a robot's heartbeat carries. Both run the SDK's headers, in both dialects, in a simulated terminal against a test server
- What an indicator keeps for its next load is tested the same way: `bash Include/themarketrobo/tools/test-session-state.sh`

### Bumping the SDK submodule pointer

Workflow when a fix lands in `TheMarketRobo/sdk-mql5-lib`:
1. From `Include/themarketrobo/`: pull the new commit on `main`.
2. From `mql5-sample-lib/` root: `git add Include/themarketrobo && git commit -m "chore: bump themarketrobo submodule to ..."`.
3. The parent `hub` repo bumps the `mql5-sample-lib` submodule pointer separately.

Two things follow from the pointer:
- **`MQL52026` compares its vendored SDK with it.** That repo's required `contract-and-sdk-drift` check reads the pointer on this repo's `main` (its `verify:local`: the checkout beside it), so it is red from the moment the pointer moves until the new SDK is vendored there.
- **A bump that moves `TMKR_SDK_VERSION` outside a release PR** also moves the version claim above, `.release-please-manifest.json` and `SDK_RELEASE_PENDING.md`, sets `bootstrap-sha` in `release-please-config.json` to this repo's newest release commit, and is squashed with a `Release-As: X.Y.Z` footer. No release carries the manifest's number then, so without the last two release-please proposes a wrong version (#51).

### MQL4/MQL5 Conventions
- Language: MQL4/MQL5 (C++-like, `.mq4`/`.mq5` source, `.mqh` headers, `.ex4`/`.ex5` compiled)
- `#property strict` is used in all sample files
- Class naming: `C` prefix (e.g., `CSampleBot`, `CSampleRobotConfig`); SDK-internal classes use the `CTMKR_` namespace prefix
- Input parameters: `Inp` prefix (e.g., `InpApiKey`, `InpDepth`)
- Global pointers: `g_` prefix, always `NULL`-initialized, always `delete` + `NULL` in `OnDeinit`
- SDK-shipped locals that might collide with vendor globals use the `tmkr_` prefix (e.g., `tmkr_i`, `tmkr_c0`, `tmkr_result`) — a recurring source of `declaration of 'X' hides global variable` warnings until SDK v1.1.1
- SDK JSON is handled via `CJAVal` (legacy) / `CTMKR_JAVal` (post-rename canonical) — same class
- SDK log messages use the `"SDK Info: "`, `"SDK Warning: "`, `"SDK Error: "` prefix; user-facing errors go through `SDKUserError()` / `TMKRUserError()`

## Local verification

**Tier 1 (`pre-commit`) and tier 2 (`pre-push`) are deliberately absent, and `commit-msg` is
deliberately present.** Up to 1.5.1 most of the MQL source here was MetaQuotes' stock files, in
UTF-16LE + CRLF, and the fleet's text hooks (trailing-whitespace, end-of-file-fixer, formatters)
would have **rewritten and corrupted** them, which is why local-ci-fast-feedback P3 skipped this
repo. Those files are gone and our four samples are UTF-8, so the reason no longer holds, but nobody
has added the two tiers yet. `commit-msg` was never at risk: it reads `.git/COMMIT_EDITMSG` (always
UTF-8, written by git) and touches no repo file. ci-cd-hardening P13 adopted it (ledger L-13).

```bash
bash tools/install-hooks.sh          # wires core.hooksPath -> .githooks (worktree-scoped)
bash tools/install-hooks.sh --check  # report only
```

The hook's rules are `tools/commit-msg.sh`, a **byte-identical copy** of hub's
`scripts/templates/commit-msg.sh`; `.githooks/commit-msg` is a thin shim that reads this repo's
types from `tools/commitlint.config.cjs`, the one commitlint config, which CI's job reads too.
🚫 Never edit the copy in place — `verify-local.sh`'s `gate0` `cmp`s it against hub's master and a
forked rule set is drift by definition. `--no-verify` is emergency-only and the commit body must say
why. CI does not lint a branch's commits: it lints the pull request's title, and on `main` the
commit that landed.

**Tier 3 — the full required-checks mirror:**

```bash
bash tools/verify-local.sh
```

(`tools/`, deliberately not the fleet-standard `scripts/`: this repo is laid over a MetaTrader data
folder, which has a `Scripts/` directory of its own, and on a case-insensitive disk
(`core.ignorecase=true`) a lowercase `scripts/` would be that same directory. Do not "normalize" the
path back.)

It mirrors `.github/workflows/ci.yml`'s `required-checks` aggregator, which aggregates **six** jobs
— `needs: [sdk-version-consistency, sdk-tls-flags, secret-defaults, mql4-support-claim, commitlint,
secret-scan]` (five from delivery-overhaul P3 until the secret scanner joined on 2026-12-14).
(This section claimed a two-job aggregator until ci-cd-hardening P13; the generated
`.github/required-checks.snapshot` is now the machine-checked
answer, asserted equal to both the `needs:` list and the live branch ruleset by hub's
`scripts/verify-ci-invariants.sh`.) One local gate per required job:

| CI job | Local gate |
|---|---|
| `sdk-version-consistency` | `tools/gate-sdk-version-consistency.sh` — **the same script ci.yml runs.** It first runs `tools/gate-submodule-urls.sh`: every submodule address is https, so a clone without a GitHub key gets the SDK. Then four assertion sites: the `TMKR_SDK_VERSION` `#define` in `Include/themarketrobo/Core/CSDKConstants.mqh`, the "Current SDK version: **vX.Y.Z**" claim in this file (the line CI parses — never reword it), `.release-please-manifest.json`, and the newest tag in the SDK submodule (three-way: ahead / equal / behind, the last waived only by `SDK_RELEASE_PENDING.md`). Since v1.5.0 it also holds the define to being the **one constant**: no string literal in `Include/themarketrobo/Services/` may carry a version-shaped number (comments and a `#property version` file-header line are skipped), and the WinINet user agent and `/robot/start`'s `sdk_version` must both read `TMKR_SDK_VERSION` |
| `sdk-tls-flags` | `tools/gate-sdk-tls-flags.sh` — same script. `TMKR_INSECURE_TLS_DEBUG` is `#define`d nowhere, and every `IGNORE_CERT` mention sits inside a guard region or a comment |
| `secret-defaults` | `tools/gate-secret-defaults.sh` — same script. No credential-shaped `input string` default or `.chr`/`.set` profile value is non-empty (UTF-16 decoded before matching). **Its second step** (gap 17 B3) is `tools/gate-licence-files.sh`: `LICENSE` matches `tools/licence.sha256`, opens with its copyright line, names each of our folders and the SDK it leaves out, and equals the SDK's text (a NOTE, never a pass, where the SDK is not checked out); `THIRD-PARTY.md` says where the SDK's MIT notice is; every tracked file is ours — none outside our folders and the root, none compiled, none with MetaQuotes' or a GPL notice in any encoding; the four sample sources never name MetaQuotes, and carry the SPDX line, the holder line and a matching `#property copyright`; no file carries the old rights-reserved line or names the retired staging host. A step, not a job: no new required context |
| `mql4-support-claim` | `tools/gate-mql4-support-claim.sh` — same script. Two invariants, each in both directions: `README.md`'s "Fully supported" claims ⇔ `COMPILE_VERIFICATION.md`'s declared state, and that state ⇔ the samples in the compile service's list (`../MQL52026/compile-service/scripts/ci/compile_smoke.py`). The second needs `MQL52026` beside this repo: CI does not have it, and the gate says so |
| `secret-scan` | `tools/gate-secret-scan.sh --submodules` — the same script the reusable `.github/workflows/secret-scan.yml` runs (ci.yml calls it; it also runs on every push to `main`, unfiltered and never cancelled). gitleaks with the default rules plus `.gitleaks.toml` over every file git would commit, this repo's and the SDK submodule's, UTF-16 transcoded to UTF-8 in a scratch copy first; a canary PEM block must be refused before the verdict counts. Every exception lives in `.gitleaks.toml` with its reason (inline `gitleaks:allow` is not honoured) |
| `commitlint` | `tools/commitlint-job.sh` — the same script ci.yml runs, a byte copy of hub's, with `tools/commitlint.config.cjs`. CI lints what lands: the pull request's title (also with the squash's ` (#N)`), or on a push to `main` the landed commit; never a range. Locally it reads `HEAD`'s message, or the title you pass: `PR_TITLE='fix(ci): …' bash tools/verify-local.sh` |

**Sites 4–5 of SDK version identity live outside this repo.** The gate checks four of the six
sites from here; the other two are in the private `aws/` repo, which this repo's CI does not check out:

| Site | Where | What it asserts |
|---|---|---|
| 4 | `aws/src/endpoints/common/sdk-integrator/test/sdk-error-codes.test.ts` | the SDK's generated error catalog matches `catalog.json`, the typed start-refusal mapping follows the codes `/robot/start` emits, and the `TMKR_SDK_VERSION` pin. It self-skips in aws CI and runs only on a laptop with this repo beside `aws/` — so it reads that laptop's **checkout**, not a gitlink |
| 5 | `aws/src/endpoints/common/sdk-integrator/src/lib/sdk-symbols.ts` `MIN_REQUIRED_SDK_VERSION` | the version that an integrated file names in the note at its top (`1.1.1`; it moves when the integrator writes code that needs a newer SDK) |

`SDK_RELEASE_PENDING.md` exists only while the newest SDK tag lags the define (the site-6 waiver);
delete it in the same change that makes tag == define. There is no waiver for sites 1–3.

The verb also runs eight **local-only** gates, labelled as such in its header so nobody mistakes
them for CI: `gate0` (the files copied from hub's masters are byte-identical to them), `commit-msg-hook`
(red-proves the hook — a bad subject must be REFUSED and a good one accepted; "the file exists" is
a claim every uninstalled hook could also make), `workflow-lint` (`tools/lint-workflows.sh` =
`actionlint` + `zizmor --pedantic` against the committed `.github/zizmor-baseline.txt`),
`ci-hygiene` (`tools/test-ci-hygiene.sh`: the Dependabot cooldown, the title-reading `commitlint`
job, no credential kept after a checkout, a time limit per job, and the other rows of its header),
`licence-redproof` (`tools/test-gate-licence-files.sh`: in a scratch copy it breaks `LICENSE`, `THIRD-PARTY.md` and the sample
headers one rule at a time, and brings a stock file back in each way one could come back; it expects `gate-licence-files.sh` to go
red each time and green on its allowed exceptions),
`annotate-tag` (`tools/test-annotate-tag.sh`: the script `release-please.yml` runs to annotate the
tag a release cuts, D-16 below, against a fake `gh`), `release-archive`
(`tools/test-build-release-archive.sh`: unpacks the archive that `tools/build-release-archive.sh` writes and compares
it with both commits; a commit without the SDK, or with a tag of another version, gets no archive), and `docs`
(`tools/test-docs.sh`: this file and the README say what the SDK, the terminals and the `aws` repo do). The workflow lint is deliberately **not** a
CI job: installing zizmor on a runner would cost more billed minutes per PR than this repo's whole
gate matrix, and running it on every workflow edit is
already a standing local duty (`../.claude/rules/local-verification.md`). If it is ever promoted,
it joins `required-checks`'s `needs:` and that header in the same PR.

The zizmor baseline is a **shrink-only ratchet**: a new finding fails, and a row that stops firing
also fails until it is deleted. 🚫 Never add a row to silence a new finding — fix the workflow, or
say in the row's reason why the risk is accepted. P13 took this repo from 26 findings to 7 (every
High to zero) by SHA-pinning every action, moving `release-please`'s write scopes onto its one job,
reading commitlint's `${{ }}` values through `env:`, and setting `persist-credentials: false` on the
four checkouts that make no later git network call. Since delivery-gates-2026-12 Phase 21 **no
checkout keeps a credential**: the SDK's tags are fetched over anonymous HTTPS (the SDK is public),
and `commitlint` runs a copied script instead of an inline install. The baseline holds two rows.

`.github/workflows/release-please.yml` runs on pushes to `main` only (release automation) — it is
not a PR gate and is not mirrored. **Its tags are annotated (hub plan fleet-zero-2026-12, D-16).**
release-please tags through the Releases API, which makes a lightweight tag; the workflow's last
step runs `tools/annotate-tag.sh`, which creates a tag object at the same commit and points the
ref at it through the git refs API (an update, never a delete, so the Release keeps its tag), and
proves the tag still peels to the release commit. An older tag is annotated by hand the same way:
`bash tools/annotate-tag.sh --repo TheMarketRobo/mql5-sample-lib --tag vX.Y.Z --expect-sha <sha>`
(`--dry-run` first prints the two calls and writes nothing).

**Maintenance contract:** any change to ci.yml's required checks (the aggregator's `needs:` list
or a mirrored step's commands) updates
`tools/verify-local.sh`'s mapping header **and** `.github/required-checks.snapshot`
(`bash ../scripts/gen-required-checks-snapshot.sh mql5-sample-lib .github/workflows/ci.yml`) in the
same PR.

**Trap — `ci.yml`'s push `paths-ignore` is three entries long on purpose.** (`Images/**` was a fourth until
gap 17 B3: the licence gate reads every tracked file, so a file added anywhere is a gate input.) Nearly everything here is
a gate input: `CLAUDE.md` and `.release-please-manifest.json` feed `sdk-version-consistency`,
`README.md`/`COMPILE_VERIFICATION.md` feed `mql4-support-claim`, every `.mq4`/`.mq5`/`.mqh`/`.chr`/
`.set` feeds the two SDK scans, and `tools/**` *is* the gate implementations. An "obvious"
`**/*.md` filter would let a version claim land on `main` unchecked. Check any new entry against the
list written into the workflow before adding it.

## The nested SDK repo (`Include/themarketrobo`)

`TheMarketRobo/sdk-mql5-lib` is a separate public repository, and since ci-cd-hardening P13 it has
CI of its own: `sdk-tls-flags` + `secret-defaults` + `commitlint` behind a `required-checks`
aggregator, `bash tools/verify-local.sh` as its tier-3 verb, and the same `commit-msg` hook. Its
gates scan **its own** tracked sources; this repo's scan the union of both trees, so the SDK's
transport is checked twice and cannot regress on either side of the gitlink. Bumping the pointer is
still the three-step flow in [Bumping the SDK submodule pointer](#bumping-the-sdk-submodule-pointer)
— now with the SDK's own PR gate in front of it.
