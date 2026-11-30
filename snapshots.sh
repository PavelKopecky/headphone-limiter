#!/bin/zsh
# Renders every popover state to PNG from fixtures (Tools/Snapshots.swift), in light and dark. Run it again with
# Increase Contrast on in System Settings for the "-contrast" variants. It compiles only the model, catalogue and
# views, so it cannot touch audio, and it never launches the app.
#
#   ./snapshots.sh [output directory]    default: dist/snapshots
set -euo pipefail
cd "${0:A:h}"

readonly output=${1:-dist/snapshots}
# The module cache is safe to share between concurrent runs; the binary is built per run.
readonly module_cache=.build/snapshots/module-cache
readonly sources=Sources/HeadphoneLimiter

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

swiftc -swift-version 6 -target arm64-apple-macos26.0 -parse-as-library -Onone \
    -module-name Snapshots -module-cache-path "$module_cache" \
    $sources/{Model,Catalog,UI}/*.swift Tools/Snapshots.swift -o "$tmp/snapshots"
"$tmp/snapshots" "$output"
