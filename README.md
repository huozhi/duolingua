# duolingua

A native offline dictionary and reader for Apple silicon Macs running macOS 26 or later.

Type a German word or inflection, or search by English, Spanish, Chinese or unaccented
pinyin (try `dianying`). The results are German dictionary entries. Glosses can span
several senses and coverage differs by language. Use the arrow keys to browse,
⌘K to focus search and ⌘[ to return after following a definition.

Paste a sentence or select Reader to split text into clickable words. Choose a source
language if automatic detection gets it wrong. Grammar labels show possible German
readings for a form. The reader does not resolve them in context.

Sentence translation uses only installed Apple Translation language pairs. Prepare
languages in macOS Language & Region settings before going offline, then choose Retry.
The app has no model downloader or cloud fallback. Pronunciation uses installed voices.
Saved entries and recent lookups stay in local preferences. Clear history in the sidebar.

## Install

[Download the latest macOS disk image](https://github.com/huozhi/duolingua/releases/latest)
or run this command in Terminal on an Apple silicon Mac with macOS 26 or later.

```sh
curl -fsSL https://github.com/huozhi/duolingua/releases/latest/download/install.sh | sh
```

The [installer](install.sh) downloads the latest DMG, checks its SHA-256 against the
release manifest, verifies the app signature and installs to `~/Applications/duolingua.app`
without sudo. Quit the app and run the same command to update. Open it with
`open ~/Applications/duolingua.app`. Installation requires internet access.
Dictionary lookup works offline.

## Build locally

Requires the macOS 26 SDK, Swift and Node.js 22.18+ or 24+. The desktop build uses
only built-in modules and the checked-in dictionary. No dependency install is needed.

```sh
sh scripts/package-desktop.sh
sh scripts/test-desktop.sh
open dist-desktop/duolingua.app
```

The build converts the [dictionary shards](data/README.md) to read-only SQLite.
Open Dictionary sources for credits and licenses. SwiftUI, SQLite, Natural Language,
AVFoundation and Translation run in the native client under [macos](macos).

Run `sh scripts/lookup.sh gegangen 房子` to query the same SQLite database from Terminal.
See [dictionary sources](data/README.md) to rebuild the underlying shards.

## Website

Use `pnpm install --frozen-lockfile` and `pnpm dev` for the homepage and source credits.
Run `pnpm build` for production and `pnpm test` for dictionary format tests.
