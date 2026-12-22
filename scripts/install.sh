#!/bin/zsh
# Builds Halo.app with Xcode, installs it to ~/Applications and relaunches it.
# Signs with an Apple Development certificate when this Mac has one for HALO_TEAM, so the Accessibility
# permission survives rebuilds. Otherwise it signs ad-hoc, which needs no Apple account.
set -euo pipefail
cd "${0:A:h}/.."

team=${HALO_TEAM:-659TVY4N4U}
if security find-certificate -a -c "Apple Development" 2>/dev/null | grep -q "$team"; then
  signing=(DEVELOPMENT_TEAM="$team")
else
  signing=(CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=)
  echo "No Apple Development certificate for team $team, so signing for this Mac only."
fi

xcodebuild build -quiet -project Halo.xcodeproj -scheme Halo -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" ONLY_ACTIVE_ARCH=YES -derivedDataPath build "${signing[@]}"
app="build/Build/Products/Release/Halo.app"
codesign --verify --strict "$app"

pkill -x Halo 2>/dev/null || true
rm -rf ~/Applications/Halo.app
mkdir -p ~/Applications
cp -R "$app" ~/Applications/
open ~/Applications/Halo.app --args "$@"
echo "Installed ~/Applications/Halo.app"
