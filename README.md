# duolingua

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

The homepage and source credits in [pages](pages) are built with
[devjar](https://github.com/huozhi/devjar). No dependency install is needed.
Use `npm run dev` to develop, `npm run build` to export static files to `dist/`
and `npm start` to preview the export. Run `npm test` for dictionary format tests.

## Optional HY-MT builds

For local translation without Apple Intelligence, save the [HY-MT 1.5 1.8B Q4_K_M weights](https://huggingface.co/tencent/HY-MT1.5-1.8B-GGUF)
as `.desktop-build/hy-mt.gguf`. This adds about 1.1 GB to each app. The Mac build
requires Homebrew llama.cpp and ggml. The iPhone installer fetches and verifies
the llama.cpp b10809 device framework and generates a separate project under
`.desktop-build` using your local signing settings. Complete the iPhone setup
below first. Run the corresponding command again for future model-enabled builds.

```sh
HY_MT_MODEL=.desktop-build/hy-mt.gguf sh scripts/package-desktop.sh
HY_MT_MODEL=.desktop-build/hy-mt.gguf sh scripts/install-iphone.sh
```

## iPhone

The native iPhone app uses iOS 26 or later and the same offline dictionary as the Mac app.
Install full Xcode with iOS support and sign in to Xcode with your Apple Account.
Connect an unlocked iPhone, trust the Mac and enable Developer Mode when prompted.

From the repository root with Node.js 22.18+ or 24+ installed, run

```sh
sh scripts/install-iphone.sh
```

The first run builds the local resources and opens the project if no signing team is set.
Select the duolingua target, open Signing & Capabilities, choose your Personal Team,
select the iPhone as the run destination and press ⌘R. If the bundle ID is taken,
choose a unique one and keep it for subsequent installs. Keep signing changes local.

If the iPhone reports **Untrusted Developer**, keep it online and open Settings →
General → VPN & Device Management → Developer App. Verify that the account is
your own and duolingua is listed before tapping Trust. Follow the prompts and
launch duolingua from the Home Screen. You do not need to reinstall it.

Run the script again to refresh the installation. For a command-line build without
editing the project, set `DEVELOPMENT_TEAM` and optionally `IPHONE_BUNDLE_ID`.
If multiple phones are connected, set `IPHONE_UDID` to the intended phone.
The script uses Xcode automatic provisioning and installs only on the selected device.
[Free Personal Team profiles expire after seven days](https://developer.apple.com/help/account/basics/about-your-developer-account).
