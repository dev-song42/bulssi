#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
destination=${1:-build}
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
bundle="$tmpdir/불씨.app"
contents="$bundle/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$destination"
swiftc -O -target "$(uname -m)-apple-macos13.0" -module-cache-path "${BULSSI_MODULE_CACHE:-$tmpdir/cache}" Sources/*.swift -o "$contents/MacOS/Bulssi"
cp -X Info.plist "$contents/Info.plist"
cp -X Bulssi.icns "$contents/Resources/"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
ditto --norsrc --noextattr "$bundle" "$destination/불씨.app"
