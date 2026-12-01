#!/bin/zsh
# Builds a release "Headphone Limiter.app" into dist/. It never launches the app.
#
#   ./build.sh          build and assemble dist/Headphone Limiter.app
#   ./build.sh --dmg    also create "dist/Headphone Limiter <version>.dmg" and its symbols,
#                       "dist/Headphone Limiter <version> (<build>).dSYM.zip"; needs a clean, committed tree
#   ./build.sh --icon   also re-render Resources/AppIcon.icns from Tools/MakeIcon.swift
#
# SIGN_IDENTITY=<codesign identity> signs with that identity (hardened runtime, secure timestamp); otherwise the app
# is signed ad hoc. With --dmg, NOTARY_PROFILE=<notarytool keychain profile> also notarizes and staples the DMG.
# The version comes from Resources/Info.plist, the build number from the git commit count.
# The symbols of the latest build are in "dist/Headphone Limiter.app.dSYM"; each DMG gets a versioned copy, which the
# next build does not replace.
set -euo pipefail
cd "${0:A:h}"

fail() {
    print -u2 "error: $*"
    exit 1
}

make_dmg=0
make_icon=0

for arg in "$@"; do
    case $arg in
        --dmg) make_dmg=1 ;;
        --icon) make_icon=1 ;;
        *) fail "unknown option '$arg' (expected --dmg or --icon)" ;;
    esac
done

readonly name="Headphone Limiter"
readonly plist=Resources/Info.plist
readonly icns=Resources/AppIcon.icns
readonly scratch=.build/release-app
readonly app="dist/$name.app"
readonly dsym="$app.dSYM"

[[ -z ${NOTARY_PROFILE:-} ]] || { (( make_dmg )) && [[ -n ${SIGN_IDENTITY:-} ]] } \
    || fail "NOTARY_PROFILE needs --dmg and SIGN_IDENTITY"
# The build number is the commit count, so a release must be exactly that commit of a full clone. Other builds work
# from a source download too, as build 0.
if (( make_dmg )); then
    [[ $(git rev-parse --is-shallow-repository 2>/dev/null) == false ]] || fail "--dmg needs a full git clone"
    { git diff --quiet HEAD && [[ -z $(git ls-files --others --exclude-standard) ]] } \
        || fail "--dmg needs a clean, committed tree"
fi
build_number=$(git rev-list --count HEAD 2>/dev/null) || build_number=0
version=$(plutil -extract CFBundleShortVersionString raw -o - "$plist") || fail "$plist has no CFBundleShortVersionString"
executable=$(plutil -extract CFBundleExecutable raw -o - "$plist") || fail "$plist has no CFBundleExecutable"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if (( make_icon )) || [[ ! -f $icns ]]; then
    swift Tools/MakeIcon.swift "$tmp" >/dev/null
    iconutil --convert icns --output "$icns" "$tmp/AppIcon.iconset"
    print "Rendered $icns"
fi

swift build -c release --arch arm64 --scratch-path "$scratch" --product "$executable"
bin=$(swift build -c release --arch arm64 --scratch-path "$scratch" --show-bin-path)

rm -rf "$app" "$dsym"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
dsymutil "$bin/$executable" -o "$dsym"
cp "$bin/$executable" "$app/Contents/MacOS/"
strip -rSTx "$app/Contents/MacOS/$executable"
cp "$plist" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$build_number" "$app/Contents/Info.plist"
cp "$icns" "$app/Contents/Resources/"

# The hardened runtime is required for notarization; ad hoc builds use it too, so they behave like releases.
if [[ -n ${SIGN_IDENTITY:-} ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$app"
else
    print -u2 "warning: signing ad hoc. macOS sees every rebuild as a new app and asks for System Audio Recording permission again; set SIGN_IDENTITY to a stable identity to keep it."
    codesign --force --options runtime --sign - "$app"
fi

codesign --verify --strict "$app"
print "Built $PWD/$app ($version, build $build_number)"

if (( make_dmg )); then
    dmg="dist/$name $version.dmg"
    mkdir "$tmp/dmg"
    ditto "$app" "$tmp/dmg/$name.app"
    ln -s /Applications "$tmp/dmg/Applications"
    rm -f "$dmg"
    diskutil image create from --format UDZO --volumeName "$name" "$tmp/dmg" "$dmg" >/dev/null
    # diskutil leaves its progress line on stderr without a newline.
    print -u2
    ditto -c -k --norsrc --noextattr --keepParent "$dsym" "dist/$name $version ($build_number).dSYM.zip"

    if [[ -n ${SIGN_IDENTITY:-} ]]; then
        codesign --force --timestamp --sign "$SIGN_IDENTITY" "$dmg"
    fi

    if [[ -n ${NOTARY_PROFILE:-} ]]; then
        xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
        xcrun stapler staple "$dmg"
    fi

    print "Built $PWD/$dmg and its symbols"
fi
