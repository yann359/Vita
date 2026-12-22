set -euo pipefail
mkdir Payload
ditto DerivedData/Build/Products/Release-iphoneos/Vita.app Payload/Vita.app
app=Payload/Vita.app
info() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
test "$(info CFBundleIdentifier)" = com.yann359.Vita
test "$(info CFBundleExecutable)" = Vita
version=$(info CFBundleShortVersionString)
info CFBundleVersion > build-number.txt
ipa=Vita-v$version.ipa
zip -qry "$ipa" Payload
unzip -tq "$ipa"
unzip -q "$ipa" -d "$RUNNER_TEMP/check"
app="$RUNNER_TEMP/check/Payload/Vita.app"
test -x "$app/Vita"
lipo "$app/Vita" -verify_arch arm64
test -s "$app/Assets.car"
test -s "$app/Foods.json"
info NSCameraUsageDescription
info CFBundleIcons
info MinimumOSVersion | grep '^26'
shasum -a 256 "$ipa" > "$ipa.sha256"
test "$(info UIDeviceFamily:0)" = 1
if info UIDeviceFamily:1 2>/dev/null; then exit 1; fi
