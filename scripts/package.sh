#!/bin/zsh
# Run after build.sh. Only release builds need the signing key.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sparkle.sh
account=kungbi.better-touch-vim
repo=https://github.com/kungbi/better-touch-vim
app="Better Touch Vim.app"
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
tag="v$version"
base="BetterTouchVim-$version"
notes="releases/$version.md"
[[ "$(uname -m)" == arm64 ]] || { echo 'Build releases on Apple Silicon.' >&2; exit 1; }
cmp Info.plist "$app/Contents/Info.plist"
bash scripts/sign-app.sh "$app" verify
[[ -f "$notes" ]] || { echo "Missing $notes" >&2; exit 1; }
[[ "$("$sparkle/bin/generate_keys" --account "$account" -p)" == "$(plutil -extract SUPublicEDKey raw Info.plist)" ]] || {
  echo 'The release key does not match the app.' >&2
  exit 1
}

mkdir -p dist
out="$(mktemp -d "$PWD/dist/$tag-XXXXXX")"
ditto -c -k --norsrc --keepParent "$app" "$out/$base.zip"
cp "$notes" "$out/$base.md"
"$sparkle/bin/generate_appcast" --account "$account" --embed-release-notes \
  --download-url-prefix "$repo/releases/download/$tag/" --link "$repo/releases/tag/$tag" \
  -o "$out/appcast.xml" "$out"
cd "$out"
"$sparkle/bin/sign_update" --account "$account" --verify appcast.xml
xpath() { xmllint --xpath "string($1)" appcast.xml; }
[[ "$(xpath '/rss/channel/*[local-name()="bundleIdentifier"]')" == "$(plutil -extract CFBundleIdentifier raw ../../Info.plist)" ]]
[[ "$(xpath '/rss/channel/item/*[local-name()="version"]')" == "$(plutil -extract CFBundleVersion raw ../../Info.plist)" ]]
[[ "$(xpath '/rss/channel/item/*[local-name()="minimumSystemVersion"]')" == "$(plutil -extract LSMinimumSystemVersion raw ../../Info.plist)" ]]
[[ "$(xpath '/rss/channel/item/enclosure/@url')" == "$repo/releases/download/$tag/$base.zip" ]]
[[ "$(xpath '/rss/channel/item/enclosure/@length')" == "$(stat -f %z "$base.zip")" ]]
signature="$(xpath '/rss/channel/item/enclosure/@*[local-name()="edSignature"]')"
"$sparkle/bin/sign_update" --account "$account" --verify "$base.zip" "$signature"
shasum -a 256 "$base.zip" appcast.xml > SHA256SUMS
shasum -a 256 -c SHA256SUMS
echo "Release ready in $out"
