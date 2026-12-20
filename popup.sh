#!/bin/bash
# Details for a clicked status-bar segment, shown as a tmux menu: unlike a popup, a click anywhere closes it
# (tmux 3.5 popups swallow clicks outside them). Usage: popup.sh <load|mem|batt|gpu> <client>
. "$(dirname "$0")/lib.sh"
details() {
case $1 in
  load)
    h "Load — $(nproc) cores, $(uptime -p)"; load_bars
    printf '1 h    %s  (2.5 min per column)\n' "$(spark $(hist 1))"; echo
    h "Top CPU (now, % of one core)"; top_cpu 10 ;;
  mem)
    h "Memory"; mem_bars
    printf 'RAM 1h %s\nswap1h %s\n' "$(spark $(hist 2))" "$(spark $(hist 3))"; echo
    h "Top memory"; top_rss 8; echo
    h "Top swap"
    for f in /proc/[0-9]*/status; do awk '/^Name/{n=$2} /^VmSwap/{if($2>0) printf "%8.0fM %s\n",$2/1024,n}' "$f" 2>/dev/null; done | sort -rn | head -5 ;;
  batt)
    h "Battery (Windows)"
    read -r pct st run < <(powershell.exe -NoProfile -Command '$b=Get-CimInstance Win32_Battery; "$($b.EstimatedChargeRemaining) $($b.BatteryStatus) $($b.EstimatedRunTime)"' 2>/dev/null | tr -d '\r')
    s=([1]="on battery" [2]="plugged in" [3]="full" [6]="charging")
    printf 'charge %s %3s %%\n' "$(bar "$pct" 12 $(( 100 - pct )))" "$pct"
    echo "state  ${s[st]:-$st}"
    (( run < 71582788 )) && echo "left   $(( run / 60 )) h $(( run % 60 )) min" ;;
  gpu)
    IFS=, read -r name ps pw util mu mt temp max < <(nvidia-smi --query-gpu=name,pstate,power.draw,utilization.gpu,memory.used,memory.total,temperature.gpu,power.max_limit --format=csv,noheader,nounits 2>/dev/null | sed 's/, */,/g')
    max=${max%.*}; [[ $max =~ ^[0-9]+$ ]] || max=${GPU_MAX_W:-150}  # laptops often report no limit
    h "$name — $ps"
    printf 'load   %s %3s %%\n' "$(bar "$util")" "$util"
    printf 'VRAM   %s %3s %%  %s / %s MiB\n' "$(bar $(( 100 * mu / mt )))" $(( 100 * mu / mt )) "$mu" "$mt"
    printf 'power  %s %5s W  (%s W max)\n' "$(bar $(( ${pw%.*} * 100 / max )))" "$pw" "$max"
    printf 'temp   %s %5s °C\n' "$(bar $(( (${temp%.*} - 30) * 100 / 57 )))" "$temp"
    r=$(nvidia-smi -q -d PERFORMANCE 2>/dev/null | awk -F' *: *' '$2=="Active"{gsub(/^ +/,"",$1); printf "%s%s", s, $1; s=", "}')
    echo "throttled ${r:-no}"
    echo; h "Last hour"
    printf 'load   %s\nVRAM   %s\npower  %s\n' "$(spark $(hist 4))" "$(spark $(hist 5))" "$(spark $(hist 6))" ;;
esac
}
case $1 in
  load|mem|gpu) open_menu "$1" "$2" 2 ;;
  *) open_menu "$1" "$2" ;;
esac
exit 0  # run-shell shows any failure in the active pane and freezes it in view mode
