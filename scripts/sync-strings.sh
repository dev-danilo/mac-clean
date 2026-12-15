#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
objects=build/DerivedData/Build/Intermediates.noindex/MacClean.build/Debug/MacClean.build/Objects-normal/arm64

scripts/build.sh Debug > /dev/null
xcrun xcstringstool sync MacClean/Resources/Localizable.xcstrings --stringsdata "$objects"/*.stringsdata
