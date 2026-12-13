#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

bundle_id="local.macclean"
target="/Applications/MacClean.app"
app="$(scripts/build.sh Release | tail -1)"

if [[ -d $target ]]; then
  existing="$(defaults read "$target/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
  if [[ $existing != $bundle_id ]]; then
    print -u2 "$target pertence a outro app ($existing). Nada foi substituído."
    exit 1
  fi
  osascript -e "tell application id \"$bundle_id\" to quit" >/dev/null 2>&1 || true
  for _ in {1..50}; do
    pgrep -x MacClean >/dev/null || break
    sleep 0.2
  done
  rm -rf "$target"
fi

ditto "$app" "$target"
open "$target"
print "Instalado em $target"
