#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

removal_pattern='trashItem|removeItem|moveItem|replaceItem|unlink\(|unlinkat\(|rename\(|renameat\(|renamex_np\(|rmdir\(|removefile\(|removefileat\(|\.recycle\(|/bin/rm|/bin/mv|"worktree", *"remove"|"remove", *"--force"|"delete", *"unavailable"|"delete", *identifier|bootout|bootstrap\b|deletelocalsnapshots|DELETE FROM|(^|[^A-Za-z])Process\('
outside_core=$(grep -rnE "$removal_pattern" MacClean Packages/MacCleanKit/Sources --include='*.swift' \
    | grep -v '^Packages/MacCleanKit/Sources/CleanCore/' \
    | grep -v '^Packages/MacCleanKit/Sources/SystemTools/ToolRunner.swift:' || true)
if [[ -n "$outside_core" ]]; then
    print -u2 "Removal APIs are only allowed in CleanCore:"
    print -u2 "$outside_core"
    exit 1
fi

swift test --package-path Packages/MacCleanKit --scratch-path build/MacCleanKit
