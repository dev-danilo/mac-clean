#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

swift test --package-path Packages/MacCleanKit --scratch-path build/MacCleanKit
