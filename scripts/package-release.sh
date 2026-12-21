#!/bin/zsh
set -euo pipefail
repo_root="${0:A:h:h}"
output_dir="${1:-/tmp/freeflow-distribution}"
mkdir -p "$output_dir"
xcodebuild -project "$repo_root/FreeFlow.xcodeproj" -scheme FreeFlow -configuration Release -derivedDataPath "$output_dir/build" build
bundle="$output_dir/build/Build/Products/Release/FreeFlow.app"
if [[ -n "${FREEFLOW_SIGNING_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$FREEFLOW_SIGNING_IDENTITY" "$bundle"
fi
codesign --verify --strict "$bundle"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$bundle/Contents/Info.plist")
build_number=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$bundle/Contents/Info.plist")
archive="$output_dir/FreeFlow-$version-$build_number.zip"
ditto -c -k --keepParent "$bundle" "$archive"
if [[ -n "${FREEFLOW_NOTARY_PROFILE:-}" ]]; then
    [[ -n "${FREEFLOW_SIGNING_IDENTITY:-}" ]] || { print -u2 'Developer ID signing is required before notarization'; exit 1; }
    xcrun notarytool submit "$archive" --keychain-profile "$FREEFLOW_NOTARY_PROFILE" --wait
    xcrun stapler staple "$bundle"
    xcrun stapler validate "$bundle"
    ditto -c -k --keepParent "$bundle" "$archive"
fi
shasum -a 256 "$archive" > "$archive.sha256"
print "Packaged: $archive"
