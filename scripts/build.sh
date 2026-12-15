#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
configuration="${1:-Release}"

signing=()
if security find-certificate -c "MacClean Local Signing" >/dev/null 2>&1; then
  signing=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="MacClean Local Signing")
fi

xcodebuild \
  -project MacClean.xcodeproj \
  -scheme MacClean \
  -configuration "$configuration" \
  -destination 'platform=macOS' \
  -derivedDataPath build/DerivedData \
  -quiet \
  "${signing[@]}" \
  build

print "$PWD/build/DerivedData/Build/Products/$configuration/MacClean.app"
