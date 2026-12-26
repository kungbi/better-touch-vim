#!/bin/zsh
# Test the current build and simulate a client one build behind. Never launch either app.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sparkle.sh
out="${1:a}"
test -s "$out/appcast.xml"
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
number="$(plutil -extract CFBundleVersion raw Info.plist)"
check="$(mktemp -d "$PWD/build/check-XXXXXX")"
xcrun swiftc -parse-as-library -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker "$sparkle" \
    scripts/CheckFeed.swift -o "$check/CheckFeed"
current="$check/Better Touch Vim.app"
hdiutil attach -readonly -noautoopen -nobrowse -mountpoint "$check/volume" "$out/BetterTouchVim-$version.dmg"
trap 'hdiutil detach "$check/volume"' EXIT
ditto "$check/volume/Better Touch Vim.app" "$current"
hdiutil detach "$check/volume"
trap - EXIT
prior="$check/previous.app"
codesign --verify --deep --strict "$current"
cmp "$current/Contents/Info.plist" Info.plist
ditto "$current" "$prior"
plutil -replace CFBundleVersion -string "$((number - 1))" "$prior/Contents/Info.plist"
if [[ "${2:-}" != --live ]]; then
    # Sparkle only accepts HTTP(S). Bind to loopback and serve just the signed feed.
    python3 - "$out/appcast.xml" "$check/port" <<'PY' &
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import sys
feed = Path(sys.argv[1]).read_bytes()
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/appcast.xml":
            return self.send_error(404)
        self.send_response(200)
        self.send_header("Content-Type", "application/xml")
        self.send_header("Content-Length", str(len(feed)))
        self.end_headers()
        self.wfile.write(feed)
with HTTPServer(("127.0.0.1", 0), Handler) as server:
    Path(sys.argv[2]).write_text(str(server.server_port))
    server.serve_forever()
PY
    server=$!
    trap 'kill "$server" 2>/dev/null || true' EXIT
    for i in {1..100}; do
        [[ ! -s "$check/port" ]] || break
        sleep 0.05
    done
    port="$(cat "$check/port")"
    for bundle in "$current" "$prior"; do
        plutil -replace SUFeedURL -string "http://127.0.0.1:$port/appcast.xml" "$bundle/Contents/Info.plist"
    done
    codesign --force --sign - "$current"
fi
codesign --force --sign - "$prior"
"$check/CheckFeed" "$current" "$number" current
"$check/CheckFeed" "$prior" "$number" new
