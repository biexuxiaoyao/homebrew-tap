# biexuxiaoyao/homebrew-tap

Homebrew tap for [CCUsageWidget](https://github.com/biexuxiaoyao/ccusage-widget) — a macOS desktop widget showing Claude Code / ccusage token usage.

## Usage

```sh
brew install --cask biexuxiaoyao/tap/ccusage-widget
```

The cask installs `CCUsageWidget.app` to `/Applications` and registers a launchd refresh job (every 10 minutes). It needs Node.js and `ccusage` on PATH (`npm install -g ccusage`).

The release zip is ad-hoc signed and **not notarized**: if macOS blocks first launch, right-click `CCUsageWidget.app` → Open once. See the [main repo README](https://github.com/biexuxiaoyao/ccusage-widget) for details.

Uninstall:

```sh
brew uninstall --cask biexuxiaoyao/tap/ccusage-widget          # app + launchd job
brew uninstall --zap --cask biexuxiaoyao/tap/ccusage-widget    # also removes refresh logs
```

## Contents

- `Casks/ccusage-widget.rb` — CCUsageWidget cask (GitHub Release asset, ad-hoc signed)