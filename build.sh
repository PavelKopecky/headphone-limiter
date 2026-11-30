#!/bin/zsh
# Builds "Headphone Limiter.app" next to this script.
set -euo pipefail
cd "${0:A:h}"
swift build -c release
APP="Headphone Limiter.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/HeadphoneLimiter" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"
