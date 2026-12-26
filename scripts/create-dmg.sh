#!/bin/zsh
set -euo pipefail
repo_root="${0:A:h:h}"
bundle="${1:?Usage: create-dmg.sh /path/to/Submix.app [output-directory]}"
output_dir="${2:-/tmp/submix-dmg}"
mkdir -p "$output_dir"
output_dir="${output_dir:A}"
bundle="${bundle:A}"
codesign --verify --strict "$bundle"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$bundle/Contents/Info.plist")
build_number=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$bundle/Contents/Info.plist")
work=$(mktemp -d "$output_dir/.dmg-work.XXXXXX")
mountpoint="$work/mounted"
cleanup() {
    if [[ -d "$mountpoint" ]] && /sbin/mount | /usr/bin/grep -Fq " on $mountpoint "; then hdiutil detach "$mountpoint" -quiet || return; fi
    rm -rf "$work"
}
trap cleanup EXIT
stage="$work/stage"
mkdir -p "$stage" "$mountpoint"
ditto "$bundle" "$stage/Submix.app"
ln -s /Applications "$stage/Applications"
resources="$stage/Submix.app/Contents/Resources"
cp "$repo_root/LICENSE" "$resources/Submix-LICENSE.txt"
cat > "$resources/Install.txt" <<'TEXT'
Submix — installation

1. Drag Submix.app to Applications.
2. Eject this disk image.
3. Open Submix from Applications. Look for its three-fader menu-bar icon.

This public beta is ad-hoc signed and NOT notarized by Apple. If macOS blocks first launch, and you trust this download, attempt to open it, then use System Settings > Privacy & Security > Open Anyway for this app. Managed Macs may prohibit this. Do not disable Gatekeeper globally.

Requirements: macOS 15 or newer, Apple Silicon.
System-audio permission is needed for app processing. Optional media keys need Accessibility; paired-device discovery needs Bluetooth. Microphone audio is not recorded.

Submix is licensed under GPL-3.0-only. The full license is included in Submix.app/Contents/Resources/Submix-LICENSE.txt. Corresponding source, build scripts, support and guides:
https://github.com/tirthdhedhi/freeflow

Boost can distort loud material; start at low hardware volume. Multi-output devices may have different audible latency.
TEXT
swift "$repo_root/scripts/dmg-background.swift" "$work/background-1x.png" "$repo_root/design/submix-logo-1024.png" 1
swift "$repo_root/scripts/dmg-background.swift" "$work/background-2x.png" "$repo_root/design/submix-logo-1024.png" 2
tiffutil -cathidpicheck "$work/background-1x.png" "$work/background-2x.png" -out "$resources/InstallBackground.tiff"
# Installer resources are embedded in the staged copy to keep the volume root clean,
# even when Finder is configured to show hidden files. Re-sign that copy afterward.
if [[ -n "${SUBMIX_NOTARY_PROFILE:-}" ]]; then
    print -u2 "DMG resource embedding requires notarizing the staged app; this script currently supports the ad-hoc beta only."
    exit 1
fi
codesign --force --options runtime --sign "${SUBMIX_SIGNING_IDENTITY:--}" "$stage/Submix.app"
codesign --verify --strict "$stage/Submix.app"
hdiutil create -volname "Submix Installer" -srcfolder "$stage" -format UDRW -ov "$work/writable.dmg" -quiet
hdiutil attach "$work/writable.dmg" -mountpoint "$mountpoint" -nobrowse -noautoopen -quiet
osascript - "$mountpoint" <<'APPLESCRIPT'
on run argv
    set diskPath to item 1 of argv
    set diskFolder to POSIX file diskPath as alias
    tell application "Finder"
        with timeout of 20 seconds
            open diskFolder
            set installerWindow to container window of diskFolder
            set current view of installerWindow to icon view
            set toolbar visible of installerWindow to false
            set statusbar visible of installerWindow to false
            set bounds of installerWindow to {200, 150, 920, 640}
            set options to icon view options of installerWindow
            set arrangement of options to not arranged
            set icon size of options to 96
            set text size of options to 13
            set backgroundFile to (POSIX file (diskPath & "/Submix.app/Contents/Resources/InstallBackground.tiff")) as alias
            set background picture of options to backgroundFile
            set position of item "Submix.app" of installerWindow to {185, 220}
            set position of item "Applications" of installerWindow to {535, 220}
            update diskFolder without registering applications
            delay 2
            close installerWindow
            delay 1
        end timeout
    end tell
end run
APPLESCRIPT
sync
hdiutil detach "$mountpoint" -quiet
image="$output_dir/Submix-$version-$build_number.dmg"
hdiutil convert "$work/writable.dmg" -format UDZO -imagekey zlib-level=9 -o "$image" -ov -quiet
hdiutil verify "$image"
(cd "$output_dir" && shasum -a 256 "${image:t}" > "${image:t}.sha256")
print "Created: $image"
