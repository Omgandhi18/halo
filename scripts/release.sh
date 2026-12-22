#!/bin/zsh
# Builds dist/Halo-<version>.dmg for other people's Macs: universal, signed with Developer ID, notarized.
# Notarizing needs a login saved once with: xcrun notarytool store-credentials halo
set -euo pipefail
cd "${0:A:h}/.."
profile=${HALO_NOTARY_PROFILE:-halo}

xcodebuild build -quiet -project Halo.xcodeproj -scheme Halo -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath build/release ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="Developer ID Application" ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  CODE_SIGN_ENTITLEMENTS=Resources/Release.entitlements OTHER_CODE_SIGN_FLAGS=--timestamp
app="build/release/Build/Products/Release/Halo.app"
codesign --verify --strict --deep "$app"

dmg="dist/Halo-$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist").dmg"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p dist
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname Halo -srcfolder "$stage" -format UDZO "$dmg"
codesign --sign "Developer ID Application" --timestamp "$dmg"

if xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1; then
  xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature -v "$dmg"
  echo "Ready to share: $dmg"
else
  echo "Signed but NOT notarized, so macOS will block it on other Macs: $dmg"
  echo "Run once, then run this script again: xcrun notarytool store-credentials $profile"
fi
