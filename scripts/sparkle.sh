#!/bin/zsh
# Source this file from the repository root.
set -eu
sparkle_version=2.11.0
sparkle_digest=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
sparkle="$PWD/build/Sparkle-$sparkle_version"
archive="$sparkle.tar.xz"
mkdir -p build
if [[ ! -f "$archive" ]]; then
  curl -fLsS --retry 3 --proto '=https' --proto-redir '=https' \
    "https://github.com/sparkle-project/Sparkle/releases/download/$sparkle_version/Sparkle-$sparkle_version.tar.xz" \
    -o "$archive.part"
  mv "$archive.part" "$archive"
fi
echo "$sparkle_digest  $archive" | shasum -a 256 --check
if [[ ! -e "$sparkle/.ready" ]]; then
  mkdir -p "$sparkle"
  tar -xf "$archive" -C "$sparkle"
  touch "$sparkle/.ready"
fi
