#!/usr/bin/env bash
set -euo pipefail

output=${1:?Specify a new DMG path}
expected=$(python3 scripts/check_release_tag.py)
app="build/macos/Build/Products/Release/Chaldea Advanced.app"
work=$(mktemp -d)
mount="$work/mounted"
mounted=false

cleanup() {
  if [[ "$mounted" == true ]]; then
    hdiutil detach "$mount"
  fi
  rm -rf "$work/image"
  rm -f "$work/local.xcconfig"
  rmdir "$mount" "$work"
}
mkdir "$mount"
trap cleanup EXIT

cat > "$work/local.xcconfig" <<'CONFIG'
CODE_SIGN_STYLE = Manual
CODE_SIGN_IDENTITY = -
DEVELOPMENT_TEAM =
PROVISIONING_PROFILE_SPECIFIER =
CONFIG

XCODE_XCCONFIG_FILE="$work/local.xcconfig" flutter build macos --release --no-pub
codesign --force --sign - --entitlements macos/Chaldea/Release.entitlements --timestamp=none "$app"
codesign --verify --deep --strict "$app"
test "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = com.cielseventh.chaldeaadvanced
test "$(plutil -extract CFBundleDisplayName raw "$app/Contents/Info.plist")" = "Chaldea Advanced"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
build=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
if [[ "$expected" != "$(printf 'version_name=%s\nbuild_number=%s' "$version" "$build")" ]]; then
  echo "Unexpected macOS package version $version+$build" >&2
  exit 1
fi
cmp res/web/chaldea-report.html "$app/Contents/Frameworks/App.framework/Resources/flutter_assets/res/web/chaldea-report.html"

mkdir "$work/image"
ditto "$app" "$work/image/Chaldea Advanced.app"
ln -s /Applications "$work/image/Applications"
cp LICENSE "$work/image/LICENSE.txt"
hdiutil create -volname Chaldea-Advanced -fs HFS+ -format UDZO -srcfolder "$work/image" "$output"
hdiutil verify "$output"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$output"
mounted=true
codesign --verify --deep --strict "$mount/Chaldea Advanced.app"
cmp "$app/Contents/MacOS/Chaldea Advanced" "$mount/Chaldea Advanced.app/Contents/MacOS/Chaldea Advanced"
