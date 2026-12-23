#!/bin/bash
# Builds build/wingman-af.app with an ad-hoc signature. Installs and starts nothing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
APP="build/wingman-af.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/Info.plist"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$APP/Contents/MacOS/wingman-af"
codesign --force --sign - "$APP"
echo "$APP"
