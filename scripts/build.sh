#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

sdk="$(xcrun --sdk macosx --show-sdk-path)"
mkdir -p build
staging="$(mktemp -d "$PWD/build/staging.XXXXXXXX")"
trap 'rm -r "$staging"' EXIT
app="$staging/PaperTab.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/ReenieBeanie.ttf Resources/ReenieBeanie-OFL.txt "$app/Contents/Resources/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cp Resources/FontQu-Smile.ttf Resources/FontQu-Smile-OFL.txt "$app/Contents/Resources/"

sips -Z 192 'img/头像.JPG' --out "$app/Contents/Resources/avatar.jpg" >/dev/null

case "${1:-universal}" in
  universal) architectures=(arm64 x86_64) ;;
  arm64|x86_64) architectures=("$1") ;;
  *) printf '%s\n' 'Usage: scripts/build.sh [universal|arm64|x86_64]' >&2; exit 1 ;;
esac

binaries=()
for architecture in "${architectures[@]}"; do
    binary="$staging/PaperTab-$architecture"
    xcrun swiftc -O -warnings-as-errors -sdk "$sdk" -target "$architecture-apple-macos13.0" \
        Sources/*.swift -o "$binary"
    binaries+=("$binary")
done
xcrun lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/PaperTab"
codesign --force --sign - "$app"
if [[ -d build/PaperTab.app ]]; then rm -r build/PaperTab.app; fi
mv "$app" build/PaperTab.app
printf '%s\n' "$PWD/build/PaperTab.app"
