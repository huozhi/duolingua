# Tria

A native offline dictionary and reader for Apple silicon Macs running macOS 26 or later.

Type a German word or inflection, or search by English, Spanish, Chinese or unaccented
pinyin (try `dianying`). The results are German dictionary entries. Glosses can span
several senses and coverage differs by language. Use the arrow keys to browse,
⌘K to focus search and ⌘[ to return after following a definition.

Paste a sentence or select Reader to split text into clickable words. Choose a source
language if automatic detection gets it wrong. Grammar labels show possible German
readings for a form. The reader does not resolve them in context.

Standard builds use the on-device Apple Intelligence model for up to 1,000
characters. Results marked **Local AI** are generated and can contain errors.
In Reader’s **…** menu, turn off **Prefer local AI** to compare with installed Apple Translation packs.
Reader also uses those packs for longer inputs, unavailable models, generation
errors, empty or unchanged output, and changes to the sequence of digits.
Prepare Apple Intelligence or the language packs in system settings before going offline.
The app has no model downloader or cloud fallback. Pronunciation uses installed voices.
Saved entries and recent lookups stay in local preferences. Clear history in the sidebar.

## Install

[Download the latest macOS disk image](https://github.com/huozhi/duolingua/releases/latest)
or run this command in Terminal on an Apple silicon Mac with macOS 26 or later.

```sh
curl -fsSL https://github.com/huozhi/duolingua/releases/latest/download/install.sh | sh
```

The [installer](install.sh) downloads the latest DMG, checks its SHA-256 against the
release manifest, verifies the app signature and installs to `~/Applications/tria.app`
without sudo. Quit the app and run the same command to update. Open it with
`open ~/Applications/tria.app`. Installation requires internet access.
Dictionary lookup works offline.

## Build locally

Requires the macOS 26 SDK, Swift and Node.js 22.18+ or 24+. The desktop build uses
only built-in modules and the checked-in dictionary. No dependency install is needed.

```sh
sh scripts/package-desktop.sh
sh scripts/test-desktop.sh
open dist-desktop/tria.app
```

The build converts the [dictionary shards](data/README.md) to read-only SQLite.
Open Dictionary sources for credits and licenses. SwiftUI, SQLite, Natural Language,
AVFoundation and Translation run in the native client under [macos](macos).

Run `sh scripts/lookup.sh gegangen 房子` to query the same SQLite database from Terminal.
See [dictionary sources](data/README.md) to rebuild the underlying shards.

## Website

The homepage and source credits in [pages](pages) are built with
[devjar](https://github.com/huozhi/devjar). No dependency install is needed.
Use `npm run dev` to develop, `npm run build` to export static files to `dist/`
and `npm start` to preview the export. Run `npm test` for dictionary format tests.

## Optional HY-MT builds

For local translation without Apple Intelligence, save the [HY-MT 1.5 1.8B Q4_K_M weights](https://huggingface.co/tencent/HY-MT1.5-1.8B-GGUF)
as `.desktop-build/hy-mt.gguf`. This adds about 1.1 GB to Tria and requires Homebrew llama.cpp and ggml.

## Update the local Mac app

Run `npm run app` from the checkout to build, test, install and reopen
`~/Applications/tria.app`. This replaces the local build even when the version
number stays the same. It uses `.desktop-build/hy-mt.gguf` when available,
or reuses the installed model. Set `HY_MT_MODEL` to choose another file.
For a build without installation, use `npm run desktop:pack`.

The [iPhone version](https://github.com/huozhi/tria/tree/archive/ios) is archived.
Its source, Xcode project and installation instructions remain on that branch.
