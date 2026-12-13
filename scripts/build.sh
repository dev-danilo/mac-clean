#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
configuration="${1:-Release}"

xcodebuild \
  -project MacClean.xcodeproj \
  -scheme MacClean \
  -configuration "$configuration" \
  -destination 'platform=macOS' \
  -derivedDataPath build/DerivedData \
  -quiet \
  build

print "$PWD/build/DerivedData/Build/Products/$configuration/MacClean.app"
