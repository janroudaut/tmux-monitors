#!/bin/bash
# tmux status-right: load, memory, swap (+ memory PSI when stalling), battery (cached 60 s, powershell is slow), GPU.
c=/tmp/tmux_batt_$UID
if [ ! -f $c ] || [ $(( $(date +%s) - $(stat -c %Y $c) )) -gt 60 ]; then
  powershell.exe -NoProfile -Command "\$b=Get-CimInstance Win32_Battery; '{0} {1}' -f \$b.EstimatedChargeRemaining,\$b.BatteryStatus" 2>/dev/null | tr -d '\r' > $c.tmp && mv $c.tmp $c
fi
read -r pct st < $c 2>/dev/null
. "$(dirname "$0")/lib.sh"
IFS=, read -r gw gu vu vt < <(nvidia-smi --query-gpu=power.draw,utilization.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | tr -d ' ')
if [ -n "$vt" ]; then
  vp=$(( 100 * vu / vt )); blocks=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
  g="${gw%.*} W $gu % · vram #[fg=#$(grad $vp)]${blocks[vp * 8 / 101]}#[fg=#88c0d0] $vp %"
fi
read -r l1 _ < /proc/loadavg
hist_add "${l1/./}" $(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} /^SwapTotal/{st=$2} /^SwapFree/{sf=$2}
  END{printf "%d %d", 100*(t-a)/t, st ? 100*(st-sf)/st : 0}' /proc/meminfo) "${gu:-0}" "${vp:-0}" "${gw%.*}"  # load×100 mem swap gpu vram W
[ "$st" = 2 ] && plug="⚡" || plug="🔋"
col="#a3be8c"; [ "${pct:-100}" -lt 35 ] && col="#ebcb8b"; [ "${pct:-100}" -lt 25 ] && col="#bf616a"
read -r l1 _ < /proc/loadavg
sys=$(awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} /^SwapTotal/{st=$2} /^SwapFree/{sf=$2}
  END{printf "mem %d %% · swap %d %%", 100*(t-a)/t, st ? 100*(st-sf)/st : 0}' /proc/meminfo)
psi=$(awk -F'[= ]' '/^some/{if ($3 >= 1) printf " #[fg=#bf616a]psi %s %%", $3}' /proc/pressure/memory 2>/dev/null)
# tmux expands @monitor (set by lib.sh while a menu is open) at each redraw
printf '#[range=user|load]#{?#{==:#{@monitor},load},#[bg=#45475a],}#[fg=#f9e2af]%s#[norange]#[bg=default] #[range=user|mem]#{?#{==:#{@monitor},mem},#[bg=#45475a],}#[fg=#cba6f7]%s%s#[norange]#[bg=default]#[fg=#6c7086] · ' "$l1" "$sys" "$psi"
printf '#[range=user|batt]#{?#{==:#{@monitor},batt},#[bg=#45475a],}#[fg=%s]%s %s %%#[norange]#[bg=default]#[fg=#6c7086] · #[range=user|gpu]#{?#{==:#{@monitor},gpu},#[bg=#45475a],}#[fg=#88c0d0]GPU %s#[norange]#[bg=default]' "$col" "$plug" "${pct:-?}" "${g:-–}"
