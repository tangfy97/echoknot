#!/bin/zsh
# Builds the App Store version of Echoknot, for TestFlight and the App Store.
#
#   scripts/appstore.sh                # signed .ipa in build/appstore
#   scripts/appstore.sh upload         # the same, sent to App Store Connect (then TestFlight)
#   scripts/appstore.sh upload 2.0 19  # with a version and build number other than project.yml's
#
# Every upload needs a build number higher than the last one. Signing is automatic: Xcode must be
# signed in to an account in team X933P26489.
set -euo pipefail
cd "$(dirname "$0")/../ios/Echoknot"

destination=${1:-export}
version=${2:-$(sed -nE 's/^ *MARKETING_VERSION: "?([^"]*)"?$/\1/p' project.yml)}
build=${3:-$(sed -nE 's/^ *CURRENT_PROJECT_VERSION: "?([^"]*)"?$/\1/p' project.yml)}
team=${TEAM_ID:-X933P26489}
out=../../build/appstore
rm -rf "$out" && mkdir -p "$out"

echo "==> Archiving Echoknot $version ($build)"
xcodegen generate --quiet
xcodebuild -project EchoknotIOS.xcodeproj -scheme EchoknotIOS -configuration Release \
  -derivedDataPath ../../build/DerivedData -destination 'generic/platform=iOS' \
  -archivePath "$out/Echoknot.xcarchive" -allowProvisioningUpdates \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" \
  DEVELOPMENT_TEAM="$team" CODE_SIGN_STYLE=Automatic \
  archive -quiet

cat > "$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>destination</key>
    <string>$destination</string>
    <key>teamID</key>
    <string>$team</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>manageAppVersionAndBuildNumber</key>
    <false/>
</dict>
</plist>
PLIST
echo "==> Exporting ($destination)"
xcodebuild -exportArchive -archivePath "$out/Echoknot.xcarchive" -exportPath "$out" \
  -exportOptionsPlist "$out/ExportOptions.plist" -allowProvisioningUpdates
ls -l "$out"
