#!/bin/zsh
set -eu
cd "$(dirname "$0")"
source scripts/sparkle.sh
# The macOS 27 Command Line Tools lack the SwiftUI @State macro plugin.
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == /Library/Developer/CommandLineTools &&
      "$(xcrun --show-sdk-version)" == 27.* && -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]]; then
  export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
# Standalone swiftc can default to the build host even with MACOSX_DEPLOYMENT_TARGET set.
minimum="$(/usr/bin/plutil -extract LSMinimumSystemVersion raw Info.plist)"
target="arm64-apple-macosx$minimum"
NAME="$(/usr/bin/plutil -extract CFBundleDisplayName raw Info.plist)"
EXECUTABLE="$(/usr/bin/plutil -extract CFBundleExecutable raw Info.plist)"
IDENTIFIER="$(/usr/bin/plutil -extract CFBundleIdentifier raw Info.plist)"
case "${1:-}" in
  "") ;;
  --beta) NAME="$NAME Beta"; IDENTIFIER="$IDENTIFIER.beta" ;;
  *) echo "Usage: zsh build.sh [--beta]" >&2; exit 2 ;;
esac
BUNDLE="$NAME.app"
# Always assemble a fresh bundle. Never copy local backups into the release.
stage="$(mktemp -d "$PWD/build/package-XXXXXX")"
APP="$stage/$BUNDLE/Contents"
BINARY="$APP/MacOS/$EXECUTABLE"
mkdir -p "$APP/MacOS" "$APP/Resources" "$APP/Frameworks"
cp Info.plist "$APP/Info.plist"
if [[ "$IDENTIFIER" == *.beta ]]; then
  plutil -replace CFBundleIdentifier -string "$IDENTIFIER" "$APP/Info.plist"
  plutil -replace CFBundleDisplayName -string "$NAME" "$APP/Info.plist"
  plutil -replace CFBundleName -string "$NAME" "$APP/Info.plist"
fi
ditto "$sparkle/Sparkle.framework" "$APP/Frameworks/Sparkle.framework"
cp "$sparkle/LICENSE" "$APP/Resources/Sparkle-LICENSE.txt"
xcrun clang -target "$target" -std=c11 -O2 -Wall -c Touch.c -o "$stage/Touch.o"
xcrun swiftc -target "$target" -swift-version 5 -parse-as-library -module-name BetterTouchVim \
  -module-cache-path "$PWD/build/cache" \
  -import-objc-header Touch.h *.swift "$stage/Touch.o" -o "$BINARY" \
  -framework SwiftUI -framework ApplicationServices -framework AppKit -framework CoreFoundation \
  -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks'
"$BINARY" --test
"$BINARY" --render
iconutil -c icns build/Icon.iconset -o "$APP/Resources/Icon.icns"
if [[ "$IDENTIFIER" == *.beta ]]; then
  codesign --force --sign - --identifier "$IDENTIFIER" "$stage/$BUNDLE"
  codesign --verify --strict --all-architectures --deep "$stage/$BUNDLE"
else
  bash scripts/sign-app.sh "$stage/$BUNDLE"
fi
"$BINARY" --probe
if [[ -e "$BUNDLE" ]]; then
  [[ ! -L "$BUNDLE" && "$(plutil -extract CFBundleIdentifier raw "$BUNDLE/Contents/Info.plist")" == "$IDENTIFIER" ]]
  mv "$BUNDLE" "$stage/previous"
fi
mv "$stage/$BUNDLE" "$BUNDLE"
echo "Built $BUNDLE"
