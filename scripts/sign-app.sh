#!/bin/bash
# Use the same local signing identity across releases. The key stays in Keychain.
set -euo pipefail
app=${1:?Expected an app bundle}
mode=${2:-sign}
identifier=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
[[ "$identifier" == "local.vimtouch.editor" ]] || { echo "Unexpected bundle identifier" >&2; exit 1; }
pin="$HOME/.config/vim-apps/codesign.sha1"
verify=(--verify --strict --all-architectures --deep)
if [[ -e "$pin" || -L "$pin" ]]; then
    fingerprint=$(cat "$pin")
    [[ "$fingerprint" =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "Invalid signing fingerprint in $pin" >&2; exit 1; }
    requirement="identifier \"$identifier\" and certificate leaf = H\"$fingerprint\""
    if [[ "$mode" == sign ]]; then
        /usr/bin/codesign --force --sign "$fingerprint" --timestamp=none --identifier "$identifier" \
            -r="designated => $requirement" "$app"
    fi
    verify+=("-R=$requirement")
elif [[ "$mode" == sign ]]; then
    echo "No local certificate configured. Using ad hoc signing." >&2
    /usr/bin/codesign --force --sign - --identifier "$identifier" "$app"
fi
/usr/bin/codesign "${verify[@]}" "$app"
