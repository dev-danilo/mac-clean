#!/bin/zsh
set -euo pipefail

state="${1:-sem descrição}"
name="${2:-MacClean}"
pid="$(pgrep -x "$name" | head -1 || true)"

if [[ -z $pid ]]; then
  print -u2 "$name não está rodando."
  exit 1
fi

memory="$(footprint --noCategories "$pid" | sed -n 's/.*Footprint: \([0-9.]* [KMG]*B\).*/\1/p' | head -1)"

cpu="$(top -l 11 -s 1 -pid "$pid" -stats cpu | awk '
  /^[0-9.]+$/ { samples[++n] = $1 }
  END {
    for (i = 2; i <= n; i++) total += samples[i]
    printf "%.1f%%", (n > 1 ? total / (n - 1) : 0)
  }')"

leak_report="$(leaks "$pid" 2>/dev/null | grep -m1 -E 'leaks? for' || true)"
leaks_found="${leak_report:-indisponível}"
leaks_found="${leaks_found#*: }"

print "| $(date +%Y-%m-%d) | $state | $memory | $cpu | $leaks_found |"
