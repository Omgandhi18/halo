#!/bin/zsh
# Builds Halo.app with Xcode, installs it to ~/Applications and relaunches it.
# The project signs with an Apple Development identity, so Accessibility permission
# survives rebuilds. Override it with HALO_SIGN_IDENTITY ("-" for ad-hoc).
set -euo pipefail
cd "${0:A:h}/.."

xcodebuild build -quiet -project Halo.xcodeproj -scheme Halo -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" ONLY_ACTIVE_ARCH=YES -derivedDataPath build ${HALO_SIGN_IDENTITY:+CODE_SIGN_IDENTITY="$HALO_SIGN_IDENTITY"}
app="build/Build/Products/Release/Halo.app"
codesign --verify --strict "$app"

pkill -x Halo 2>/dev/null || true
rm -rf ~/Applications/Halo.app
mkdir -p ~/Applications
cp -R "$app" ~/Applications/
open ~/Applications/Halo.app --args "$@"
echo "Installed ~/Applications/Halo.app"
