#!/bin/zsh
# Called by package.sh with a signed app and a fresh output path.
set -euo pipefail
app="${1:a}"
image="${2:a}"
work="$(mktemp -d "$PWD/build/dmg-XXXXXX")"
trap 'rm -rf "$work"' EXIT
disk="$work/disk"
mkdir -p "$disk/.background"
ditto "$app" "$disk/Better Touch Vim.app"
ln -s /Applications "$disk/Applications"
cp "$app/Contents/Resources/Icon.icns" "$disk/.VolumeIcon.icns"
xcrun SetFile -a C "$disk"

xcrun swiftc -module-cache-path build/ModuleCache scripts/InstallerArtwork.swift -o "$work/art"
"$work/art" "$work"
tiffutil -cathidpicheck "$work/scene-1x.tiff" "$work/scene-2x.tiff" -out "$disk/.background/scene.tiff"

# The Finder background alias needs the catalog IDs assigned by makehybrid.
mkfile 8196 "$disk/.DS_Store"
hdiutil makehybrid -hfs -hfs-volume-name "Better Touch Vim" -hfs-openfolder "$disk" \
    -o "$work/source.dmg" "$disk"
python3 -B scripts/InstallerLayout.py "$work/source.dmg" "$disk"
hdiutil convert "$work/source.dmg" -format UDZO -o "$image" -quiet
hdiutil verify "$image"
