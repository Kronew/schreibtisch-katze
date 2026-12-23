#!/bin/bash
# Baut Katze.app in diesem Ordner. Mit --start wird eine laufende Katze ersetzt und die neue gestartet.
set -euo pipefail
cd "$(dirname "$0")"
APP=Katze.app
NEU=$(mktemp -d); trap 'rm -rf "$NEU"' EXIT
swiftc -O -wmo -swift-version 5 quellen/*.swift -o "$NEU/Katze"
mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/Info.plist"
[ "${1:-}" = "--start" ] && { pkill -f "$PWD/$APP/Contents/MacOS/Katze" || true; sleep 0.3; }
rm -f "$APP/Contents/MacOS/Katze"; cp "$NEU/Katze" "$APP/Contents/MacOS/Katze"
codesign --force --sign - "$APP" 2>/dev/null
echo "Fertig: $PWD/$APP"
if [ "${1:-}" = "--start" ]; then open "$APP"; fi
