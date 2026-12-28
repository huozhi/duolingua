#!/bin/sh
# Use Xcode's local account and automatic signing. No secrets go in the repository.
set -eu
cd "$(dirname "$0")/.."
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
  echo "Install Xcode with iOS support and complete its first launch." >&2
  exit 1
fi

sh scripts/prepare-dictionary.sh
if [ -z "${DEVELOPMENT_TEAM:-}" ] && ! grep -q 'DEVELOPMENT_TEAM = [A-Z0-9]' duolingua.xcodeproj/project.pbxproj; then
  echo "Choose your Personal Team under Signing & Capabilities, select your iPhone and press Run."
  open duolingua.xcodeproj
  exit 0
fi

device=${IPHONE_UDID:-}
if [ -z "$device" ]; then
  device=$(xcrun xcdevice list --timeout 8 | node --input-type=module -e '
    import { readFileSync } from "node:fs";
    const phones = JSON.parse(readFileSync(0, "utf8")).filter(d =>
      !d.simulator && d.available && d.modelCode?.startsWith("iPhone") && d.interface === "usb");
    if (phones.length !== 1) {
      console.error("Connect one unlocked, trusted iPhone by USB, or set IPHONE_UDID.");
      process.exit(1);
    }
    console.log(phones[0].identifier);
  ')
fi

set --
if [ -n "${DEVELOPMENT_TEAM:-}" ]; then
  set -- "DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM"
fi
if [ -n "${IPHONE_BUNDLE_ID:-}" ]; then
  set -- "$@" "PRODUCT_BUNDLE_IDENTIFIER=$IPHONE_BUNDLE_ID"
fi
derived=.desktop-build/iphone
project=duolingua.xcodeproj
if [ -n "${HY_MT_MODEL:-}" ]; then
  test "$(basename "$HY_MT_MODEL")" = hy-mt.gguf || { echo "Expected hy-mt.gguf"; exit 1; }
  archive=.desktop-build/llama-ios.zip
  if [ ! -f "$archive" ]; then
    curl -fL --retry 2 -o "$archive" https://github.com/ggml-org/llama.cpp/releases/download/b10809/llama-b10809-xcframework.zip
  fi
  echo "d6813b3b6c73728a19f0bc0d1d7cea04ccdb07f9583c1d930c0b38af2377606d  $archive" | shasum -a 256 -c -
  unzip -oq "$archive" '*/ios-arm64/*' -d .desktop-build/iphone-llama
  node scripts/iphone-model.mjs
  project=.desktop-build/duolingua.xcodeproj
fi
xcodebuild -project "$project" -scheme duolingua -configuration Debug \
  -derivedDataPath "$derived" -destination "platform=iOS,id=$device" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration "$@" build
app="$derived/Build/Products/Debug-iphoneos/duolingua.app"
codesign --verify --strict "$app"
bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
xcrun devicectl device install app --device "$device" "$app"
echo "Installed $bundle. Launching on iPhone..."
if ! xcrun devicectl device process launch --device "$device" "$bundle"; then
  cat >&2 <<'HELP'
Installation succeeded, but the app could not launch.
If the iPhone shows "Untrusted Developer", connect it to the internet and open
Settings > General > VPN & Device Management > Developer App.
Verify your own Xcode account and duolingua before tapping Trust.
Follow the prompts, then open duolingua from the Home Screen.
HELP
  exit 1
fi
