#!/bin/zsh
set -eu
cd "$(dirname "$0")"
source scripts/sparkle.sh
# Standalone swiftc can default to the build host even with MACOSX_DEPLOYMENT_TARGET set.
minimum="$(/usr/bin/plutil -extract LSMinimumSystemVersion raw Info.plist)"
target="arm64-apple-macosx$minimum"
NAME="$(/usr/bin/plutil -extract CFBundleDisplayName raw Info.plist)"
BUNDLE="$NAME.app"
EXECUTABLE="$(/usr/bin/plutil -extract CFBundleExecutable raw Info.plist)"
IDENTIFIER="$(/usr/bin/plutil -extract CFBundleIdentifier raw Info.plist)"
# Always assemble a fresh bundle. Never copy local backups into the release.
stage="$(mktemp -d "$PWD/build/package-XXXXXX")"
APP="$stage/$BUNDLE/Contents"
BINARY="$APP/MacOS/$EXECUTABLE"
mkdir -p "$APP/MacOS" "$APP/Resources" "$APP/Frameworks"
cp Info.plist "$APP/Info.plist"
ditto "$sparkle/Sparkle.framework" "$APP/Frameworks/Sparkle.framework"
cp "$sparkle/LICENSE" "$APP/Resources/Sparkle-LICENSE.txt"
xcrun clang -target "$target" -std=c11 -O2 -Wall -c Touch.c -o "$stage/Touch.o"
xcrun swiftc -target "$target" -swift-version 5 -parse-as-library -module-name BetterTouchVim \
  -import-objc-header Touch.h *.swift "$stage/Touch.o" -o "$BINARY" \
  -framework SwiftUI -framework ApplicationServices -framework AppKit -framework CoreFoundation \
  -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks'
"$BINARY" --test
"$BINARY" --render
iconutil -c icns build/Icon.iconset -o "$APP/Resources/Icon.icns"
bash scripts/sign-app.sh "$stage/$BUNDLE"
"$BINARY" --probe
if [[ -e "$BUNDLE" ]]; then
  [[ ! -L "$BUNDLE" && "$(plutil -extract CFBundleIdentifier raw "$BUNDLE/Contents/Info.plist")" == "$IDENTIFIER" ]]
  mv "$BUNDLE" "$stage/previous"
fi
mv "$stage/$BUNDLE" "$BUNDLE"
echo "Built $BUNDLE"
