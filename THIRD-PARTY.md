# Third-party files

This repository holds no file that someone else wrote.

Up to release 1.5.1 it also held a copy of the standard library, the examples and the profiles that
MetaQuotes ships with MetaTrader. They are not ours to publish, so release 1.5.2 removed them. The
older releases and the git history still hold those files, under their own notices, and
[`LICENSE`](LICENSE) has never covered them.

## What you need from elsewhere

| What | Where it comes from | Its terms |
|---|---|---|
| MetaTrader's standard library. The SDK includes `Object.mqh`, `Arrays/ArrayObj.mqh` and `Arrays/ArrayString.mqh` from it | Your own MetaTrader installation: it is already in the `Include` folder of its data folder | MetaQuotes' terms for MetaTrader. We do not give you a copy |
| The SDK, in `Include/themarketrobo/` | A git submodule: the separate repository `TheMarketRobo/sdk-mql5-lib` | [`Include/themarketrobo/LICENSE`](Include/themarketrobo/LICENSE). One of its files, `Services/CWinINetHttpService.mqh`, adapts a file under the MIT licence, whose notice is in [`Include/themarketrobo/THIRD-PARTY-NOTICES.md`](Include/themarketrobo/THIRD-PARTY-NOTICES.md) |

`tools/gate-licence-files.sh` keeps the first sentence true. It fails when a file lands outside our own
folders, when a compiled program is added, or when a file carries MetaQuotes' notice or a GPL notice.
