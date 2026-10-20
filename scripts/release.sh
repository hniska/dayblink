#!/usr/bin/env bash
# Build, sign with Developer ID, notarize and staple Dayblink.
#
# Needs:
#   TEAM_ID          Apple Developer Team ID (for example 3CQ58K6Y3R)
#   NOTARY_PROFILE   notarytool keychain profile
#                    (create it one time: xcrun notarytool store-credentials <profile> --apple-id … --team-id …)
set -euo pipefail

: "${TEAM_ID:?Set TEAM_ID}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE}"

cd "$(dirname "$0")/.."
BUILD=build/release
ARCHIVE="$BUILD/Dayblink.xcarchive"
EXPORT="$BUILD/export"
rm -rf "$BUILD"
mkdir -p "$BUILD"

mise run gen

xcodebuild archive \
  -scheme Dayblink \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Developer ID Application"

cat > "$BUILD/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>${TEAM_ID}</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Developer ID Application</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" -exportOptionsPlist "$BUILD/ExportOptions.plist"

APP="$EXPORT/Dayblink.app"
ZIP="$BUILD/Dayblink.zip"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
rm "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
spctl --assess --type execute --verbose "$APP"
echo "Done: $ZIP"
